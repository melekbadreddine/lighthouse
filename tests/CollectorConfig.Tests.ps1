BeforeAll {
    Import-Module (Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1') -Force
    $script:Module = Get-Module -Name Lighthouse
}

AfterAll {
    Remove-Module -Name Lighthouse -Force -ErrorAction SilentlyContinue
}

Describe 'OTLP endpoint resolution' {
    It 'defaults to port 4317 over plaintext HTTP' {
        $result = & $script:Module { param($Endpoint) Resolve-LighthouseOtlpEndpoint -Endpoint $Endpoint } 'signoz.example'

        $result.Endpoint | Should -Be 'signoz.example:4317'
        $result.Insecure | Should -BeTrue
        $result.Scheme | Should -Be 'http'
    }

    It 'keeps an explicit HTTP port' {
        $result = & $script:Module { param($Endpoint) Resolve-LighthouseOtlpEndpoint -Endpoint $Endpoint } 'http://127.0.0.1:4318'

        $result.Endpoint | Should -Be '127.0.0.1:4318'
        $result.Insecure | Should -BeTrue
    }

    It 'uses TLS semantics for HTTPS' {
        $result = & $script:Module { param($Endpoint) Resolve-LighthouseOtlpEndpoint -Endpoint $Endpoint } 'https://signoz.example'

        $result.Endpoint | Should -Be 'signoz.example:4317'
        $result.Insecure | Should -BeFalse
    }

    It 'supports IPv6 endpoints' {
        $result = & $script:Module { param($Endpoint) Resolve-LighthouseOtlpEndpoint -Endpoint $Endpoint } 'http://[::1]:4318'

        $result.Endpoint | Should -Be '[::1]:4318'
    }

    It 'rejects a path in the endpoint' {
        {
            & $script:Module { param($Endpoint) Resolve-LighthouseOtlpEndpoint -Endpoint $Endpoint } 'http://signoz.example:4317/v1/traces'
        } | Should -Throw '*must not contain a path*'
    }

    It 'rejects embedded credentials' {
        {
            & $script:Module { param($Endpoint) Resolve-LighthouseOtlpEndpoint -Endpoint $Endpoint } 'http://user:secret@signoz.example:4317'
        } | Should -Throw '*must not contain credentials*'
    }
}

Describe 'Linux collector configuration' {
    It 'renders host metrics, journald, file logs, and resource tags' {
        $config = & $script:Module {
            param($LogFiles)
            ConvertTo-LighthouseCollectorConfig -OS linux -HostName 'collector-1' -Environment 'production' -OtlpEndpoint 'http://127.0.0.1:4317' -LogFiles $LogFiles
        } @('/var/log/syslog')

        $config | Should -Match 'hostmetrics:'
        $config | Should -Match 'system\.filesystem\.utilization:'
        $config | Should -Match 'journald:'
        $config | Should -Match 'filelog:'
        $config | Should -Match "- '/var/log/syslog'"
        $config | Should -Match "host\.name\r?\n\s+value: 'collector-1'"
        $config | Should -Match "os\.type\r?\n\s+value: 'linux'"
        $config | Should -Match "deployment\.environment\r?\n\s+value: 'production'"
        $config | Should -Match "environment\r?\n\s+value: 'production'"
        $config | Should -Match "endpoint: '127\.0\.0\.1:4317'"
        $config | Should -Match 'insecure: true'
        $config | Should -Match 'receivers: \[journald, filelog\]'
        $config | Should -Not -Match '__[A-Z0-9_]+__'
    }

    It 'omits the file log receiver when no files are selected' {
        $config = & $script:Module {
            ConvertTo-LighthouseCollectorConfig -OS linux -HostName 'collector-1' -Environment 'production' -OtlpEndpoint 'http://127.0.0.1:4317'
        }

        $config | Should -Match 'journald:'
        $config | Should -Not -Match 'filelog:'
        $config | Should -Match 'receivers: \[journald\]'
    }

    It 'rejects a relative log file path' {
        {
            & $script:Module {
                ConvertTo-LighthouseCollectorConfig -OS linux -HostName 'collector-1' -Environment 'production' -OtlpEndpoint 'http://127.0.0.1:4317' -LogFiles @('var/log/syslog')
            }
        } | Should -Throw '*must be absolute*'
    }
}

Describe 'Windows collector configuration' {
    It 'renders host metrics, all three event logs, and resource tags' {
        $config = & $script:Module {
            ConvertTo-LighthouseCollectorConfig -OS windows -HostName 'collector-2' -Environment 'staging' -OtlpEndpoint 'https://signoz.example:4317'
        }

        $config | Should -Match 'hostmetrics:'
        $config | Should -Match 'system\.filesystem\.utilization:'
        $config | Should -Match 'windows_event_log/application:'
        $config | Should -Match 'channel: Application'
        $config | Should -Match 'windows_event_log/system:'
        $config | Should -Match 'channel: System'
        $config | Should -Match 'windows_event_log/security:'
        $config | Should -Match 'channel: Security'
        $config | Should -Match "host\.name\r?\n\s+value: 'collector-2'"
        $config | Should -Match "os\.type\r?\n\s+value: 'windows'"
        $config | Should -Match "deployment\.environment\r?\n\s+value: 'staging'"
        $config | Should -Match "endpoint: 'signoz\.example:4317'"
        $config | Should -Match 'insecure: false'
        $config | Should -Not -Match 'journald:'
        $config | Should -Not -Match 'filelog:'
        $config | Should -Not -Match '__[A-Z0-9_]+__'
    }

    It 'rejects log files on Windows' {
        {
            & $script:Module {
                ConvertTo-LighthouseCollectorConfig -OS windows -HostName 'collector-2' -Environment 'staging' -OtlpEndpoint 'https://signoz.example:4317' -LogFiles @('C:\logs\app.log')
            }
        } | Should -Throw '*only supported for Linux*'
    }
}

Describe 'Collector configuration validation' {
    It 'rejects an invalid host name' {
        {
            & $script:Module {
                ConvertTo-LighthouseCollectorConfig -OS linux -HostName 'bad host' -Environment 'production' -OtlpEndpoint 'http://127.0.0.1:4317'
            }
        } | Should -Throw '*Host name*'
    }

    It 'rejects an invalid environment name' {
        {
            & $script:Module {
                ConvertTo-LighthouseCollectorConfig -OS linux -HostName 'collector-1' -Environment 'bad env' -OtlpEndpoint 'http://127.0.0.1:4317'
            }
        } | Should -Throw '*Environment*'
    }
}
