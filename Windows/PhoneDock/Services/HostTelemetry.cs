using System.Diagnostics;
using System.IO;
using System.Net.NetworkInformation;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;

namespace PhoneDock.Services;

internal static class HostTelemetry
{
    private static readonly object Gate = new();
    private static ulong previousIdle, previousKernel, previousUser;
    private static long previousReceived, previousSent;
    private static long previousSampleTicks;

    public static JsonObject Capture()
    {
        var now = DateTimeOffset.UtcNow;
        var (cpu, memoryUsed, memoryTotal) = ReadCPUAndMemory();
        var (diskUsed, diskTotal) = ReadDisk();
        var (receiveRate, transmitRate) = ReadNetwork();
        return new JsonObject
        {
            ["sampledAt"] = now.ToUnixTimeSeconds(),
            ["cpuUsagePercent"] = cpu is null ? null : JsonValue.Create(Math.Round(cpu.Value, 1)),
            ["memoryUsedBytes"] = memoryUsed is null ? null : JsonValue.Create(memoryUsed.Value),
            ["memoryTotalBytes"] = memoryTotal is null ? null : JsonValue.Create(memoryTotal.Value),
            ["diskUsedBytes"] = diskUsed is null ? null : JsonValue.Create(diskUsed.Value),
            ["diskTotalBytes"] = diskTotal is null ? null : JsonValue.Create(diskTotal.Value),
            ["networkReceiveBytesPerSecond"] = receiveRate is null ? null : JsonValue.Create(Math.Round(receiveRate.Value, 1)),
            ["networkTransmitBytesPerSecond"] = transmitRate is null ? null : JsonValue.Create(Math.Round(transmitRate.Value, 1)),
            ["gpuUsagePercent"] = null
        };
    }

    private static (double? cpu, ulong? used, ulong? total) ReadCPUAndMemory()
    {
        double? cpu = null;
        try
        {
            if (GetSystemTimes(out var idle, out var kernel, out var user))
            {
                var idleValue = ToUInt64(idle);
                var kernelValue = ToUInt64(kernel);
                var userValue = ToUInt64(user);
                lock (Gate)
                {
                    if (previousKernel != 0 || previousUser != 0)
                    {
                        var totalDelta = (kernelValue - previousKernel) + (userValue - previousUser);
                        var idleDelta = idleValue - previousIdle;
                        if (totalDelta > 0 && idleDelta <= totalDelta)
                            cpu = Math.Clamp((double)(totalDelta - idleDelta) / totalDelta * 100, 0, 100);
                    }
                    previousIdle = idleValue;
                    previousKernel = kernelValue;
                    previousUser = userValue;
                }
            }
        }
        catch { }

        try
        {
            var status = new MemoryStatusEx { Length = (uint)Marshal.SizeOf<MemoryStatusEx>() };
            if (GlobalMemoryStatusEx(ref status) && status.TotalPhysical >= status.AvailablePhysical)
                return (cpu, status.TotalPhysical - status.AvailablePhysical, status.TotalPhysical);
        }
        catch { }
        return (cpu, null, null);
    }

    private static (ulong? used, ulong? total) ReadDisk()
    {
        try
        {
            var systemRoot = Path.GetPathRoot(Environment.SystemDirectory);
            if (string.IsNullOrWhiteSpace(systemRoot)) return (null, null);
            var drive = new DriveInfo(systemRoot);
            if (!drive.IsReady || drive.DriveType != DriveType.Fixed) return (null, null);
            var total = (ulong)drive.TotalSize;
            var free = (ulong)drive.AvailableFreeSpace;
            return (total >= free ? total - free : null, total);
        }
        catch { return (null, null); }
    }

    private static (double? receive, double? transmit) ReadNetwork()
    {
        try
        {
            long received = 0, sent = 0;
            foreach (var adapter in NetworkInterface.GetAllNetworkInterfaces())
            {
                if (adapter.OperationalStatus != OperationalStatus.Up ||
                    adapter.NetworkInterfaceType is NetworkInterfaceType.Loopback or NetworkInterfaceType.Tunnel)
                    continue;
                var stats = adapter.GetIPv4Statistics();
                received += stats.BytesReceived;
                sent += stats.BytesSent;
            }

            var ticks = Stopwatch.GetTimestamp();
            lock (Gate)
            {
                var elapsed = previousSampleTicks == 0 ? 0 :
                    (double)(ticks - previousSampleTicks) / Stopwatch.Frequency;
                var receiveRate = elapsed > 0 && received >= previousReceived
                    ? (double?)(received - previousReceived) / elapsed : null;
                var transmitRate = elapsed > 0 && sent >= previousSent
                    ? (double?)(sent - previousSent) / elapsed : null;
                previousReceived = received;
                previousSent = sent;
                previousSampleTicks = ticks;
                return (receiveRate, transmitRate);
            }
        }
        catch { return (null, null); }
    }

    private static ulong ToUInt64(FILETIME value) =>
        ((ulong)value.High << 32) | value.Low;

    [StructLayout(LayoutKind.Sequential)]
    private struct FILETIME { public uint Low; public uint High; }

    [StructLayout(LayoutKind.Sequential)]
    private struct MemoryStatusEx
    {
        public uint Length, MemoryLoad;
        public ulong TotalPhysical, AvailablePhysical, TotalPageFile, AvailablePageFile,
            TotalVirtual, AvailableVirtual, AvailableExtendedVirtual;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetSystemTimes(out FILETIME idle, out FILETIME kernel, out FILETIME user);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GlobalMemoryStatusEx(ref MemoryStatusEx buffer);
}
