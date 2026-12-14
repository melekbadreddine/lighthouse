function Invoke-LighthouseProcess {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [string] $FilePath,

        [AllowEmptyCollection()]
        [string[]] $ArgumentList = @(),

        [string] $WorkingDirectory,

        [switch] $IgnoreExitCode
    )

    if ([string]::IsNullOrWhiteSpace($FilePath)) {
        throw 'The executable path cannot be empty.'
    }

    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory) -and
        -not (Test-Path -LiteralPath $WorkingDirectory -PathType Container)) {
        throw "The working directory '$WorkingDirectory' does not exist."
    }

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $FilePath
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.CreateNoWindow = $true

    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
        $startInfo.WorkingDirectory = $WorkingDirectory
    }

    foreach ($argument in $ArgumentList) {
        $startInfo.ArgumentList.Add($argument)
    }

    $process = [System.Diagnostics.Process]::new()
    try {
        $process.StartInfo = $startInfo
        if (-not $process.Start()) {
            throw "Failed to start '$FilePath'."
        }

        $standardOutputTask = $process.StandardOutput.ReadToEndAsync()
        $standardErrorTask = $process.StandardError.ReadToEndAsync()
        $process.WaitForExit()

        $standardOutput = $standardOutputTask.GetAwaiter().GetResult()
        $standardError = $standardErrorTask.GetAwaiter().GetResult()
        $exitCode = $process.ExitCode
    }
    finally {
        $process.Dispose()
    }

    $result = [pscustomobject]@{
        FilePath         = $FilePath
        Arguments        = $ArgumentList
        WorkingDirectory = $WorkingDirectory
        ExitCode         = $exitCode
        StandardOutput   = $standardOutput
        StandardError    = $standardError
    }

    if ($exitCode -ne 0 -and -not $IgnoreExitCode) {
        $details = [System.Collections.Generic.List[string]]::new()
        if (-not [string]::IsNullOrWhiteSpace($standardOutput)) {
            $details.Add("stdout:$([Environment]::NewLine)$($standardOutput.TrimEnd())")
        }
        if (-not [string]::IsNullOrWhiteSpace($standardError)) {
            $details.Add("stderr:$([Environment]::NewLine)$($standardError.TrimEnd())")
        }

        $message = "Command '$FilePath $($ArgumentList -join ' ')' failed with exit code $exitCode."
        if ($details.Count -gt 0) {
            $message = '{0}{1}{2}' -f $message, [Environment]::NewLine, ($details -join [Environment]::NewLine)
        }

        throw $message
    }

    return $result
}
