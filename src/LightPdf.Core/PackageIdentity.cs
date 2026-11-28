using System.Runtime.InteropServices;
using System.Runtime.Versioning;

namespace LightPdf.Core;

/// <summary>
/// Whether this process runs as an MSIX package (Microsoft Store build) or unpackaged
/// (Inno Setup installer, portable zip). Packaged builds get their .pdf association from the
/// package manifest, so they must not write it to the registry themselves.
/// </summary>
[SupportedOSPlatform("windows")]
public static partial class PackageIdentity
{
    private const int ErrorSuccess = 0;
    private const int ErrorInsufficientBuffer = 122;

    private static readonly Lazy<string?> s_aumid = new(QueryApplicationUserModelId);

    /// <summary>True when running from an MSIX package.</summary>
    public static bool IsPackaged => ApplicationUserModelId is not null;

    /// <summary>The package's app id (<c>&lt;PackageFamilyName&gt;!App</c>), or null when unpackaged.</summary>
    public static string? ApplicationUserModelId => s_aumid.Value;

    private static unsafe string? QueryApplicationUserModelId()
    {
        // Unpackaged processes get APPMODEL_ERROR_NO_APPLICATION (15703) here; packaged ones get
        // ERROR_INSUFFICIENT_BUFFER with the required length (including the terminating null).
        uint length = 0;
        int result = GetCurrentApplicationUserModelId(ref length, null);
        if (result != ErrorInsufficientBuffer || length == 0) return null;

        char[] buffer = new char[length];
        fixed (char* p = buffer)
        {
            if (GetCurrentApplicationUserModelId(ref length, p) != ErrorSuccess) return null;
        }
        return new string(buffer, 0, (int)length - 1);
    }

    [LibraryImport("kernel32.dll")]
    private static unsafe partial int GetCurrentApplicationUserModelId(ref uint applicationUserModelIdLength, char* applicationUserModelId);
}
