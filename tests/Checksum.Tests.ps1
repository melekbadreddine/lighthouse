BeforeAll {
    Import-Module (Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1') -Force
    $script:Module = Get-Module -Name Lighthouse
    $script:ChecksumRoot = Join-Path -Path $TestDrive -ChildPath 'checksums'
    New-Item -ItemType Directory -Path $script:ChecksumRoot -Force | Out-Null
}

AfterAll {
    Remove-Module -Name Lighthouse -Force -ErrorAction SilentlyContinue
}

Describe 'Checksum verification' {
    BeforeEach {
        $script:SamplePath = Join-Path -Path $script:ChecksumRoot -ChildPath "sample-$([guid]::NewGuid().ToString('N')).txt"
        Set-Content -LiteralPath $script:SamplePath -Value 'lighthouse checksum test' -Encoding utf8NoBOM
        $script:SampleHash = (Get-FileHash -LiteralPath $script:SamplePath -Algorithm SHA256).Hash
    }

    It 'accepts a matching hash' {
        $result = & $script:Module {
            param($Path, $ExpectedHash)
            Test-LighthouseChecksum -Path $Path -ExpectedHash $ExpectedHash
        } $script:SamplePath $script:SampleHash

        $result | Should -BeTrue
    }

    It 'rejects a mismatched hash' {
        $wrongHash = '0' * 64
        $result = & $script:Module {
            param($Path, $ExpectedHash)
            Test-LighthouseChecksum -Path $Path -ExpectedHash $ExpectedHash
        } $script:SamplePath $wrongHash

        $result | Should -BeFalse
    }

    It 'throws when confirming a mismatched hash' {
        $wrongHash = '0' * 64
        {
            & $script:Module {
                param($Path, $ExpectedHash)
                Confirm-LighthouseChecksum -Path $Path -ExpectedHash $ExpectedHash
            } $script:SamplePath $wrongHash
        } | Should -Throw '*Checksum mismatch*'
    }

    It 'returns the verified hash' {
        $result = & $script:Module {
            param($Path, $ExpectedHash)
            Confirm-LighthouseChecksum -Path $Path -ExpectedHash $ExpectedHash
        } $script:SamplePath $script:SampleHash

        $result | Should -Be $script:SampleHash
    }

    It 'parses a checksum file with a file name' {
        $checksumPath = Join-Path -Path $script:ChecksumRoot -ChildPath 'checksums.txt'
        Set-Content -LiteralPath $checksumPath -Value ("{0}  sample.tar.gz" -f $script:SampleHash) -Encoding utf8NoBOM

        $result = & $script:Module {
            param($Path)
            Get-LighthouseChecksumFromFile -Path $Path -FileName 'sample.tar.gz'
        } $checksumPath

        $result | Should -Be $script:SampleHash.ToLowerInvariant()
    }

    It 'parses a checksum file with a binary marker' {
        $checksumPath = Join-Path -Path $script:ChecksumRoot -ChildPath 'binary-checksums.txt'
        Set-Content -LiteralPath $checksumPath -Value ("{0} *sample.zip" -f $script:SampleHash) -Encoding utf8NoBOM

        $result = & $script:Module {
            param($Path)
            Get-LighthouseChecksumFromFile -Path $Path -FileName 'sample.zip'
        } $checksumPath

        $result | Should -Be $script:SampleHash.ToLowerInvariant()
    }

    It 'parses a checksum file containing only a hash' {
        $checksumPath = Join-Path -Path $script:ChecksumRoot -ChildPath 'hash-only.txt'
        Set-Content -LiteralPath $checksumPath -Value $script:SampleHash -Encoding utf8NoBOM

        $result = & $script:Module {
            param($Path)
            Get-LighthouseChecksumFromFile -Path $Path
        } $checksumPath

        $result | Should -Be $script:SampleHash.ToLowerInvariant()
    }

    It 'throws when the checksum file has no match' {
        $checksumPath = Join-Path -Path $script:ChecksumRoot -ChildPath 'missing.txt'
        Set-Content -LiteralPath $checksumPath -Value ("{0}  other.tar.gz" -f $script:SampleHash) -Encoding utf8NoBOM

        {
            & $script:Module {
                param($Path)
                Get-LighthouseChecksumFromFile -Path $Path -FileName 'sample.tar.gz'
            } $checksumPath
        } | Should -Throw '*No checksum*'
    }

    It 'throws when the file is missing' {
        {
            & $script:Module {
                param($Path)
                Test-LighthouseChecksum -Path $Path -ExpectedHash ('0' * 64)
            } (Join-Path -Path $TestDrive -ChildPath 'does-not-exist.bin')
        } | Should -Throw '*missing file*'
    }
}
