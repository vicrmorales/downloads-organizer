@{
    Severity     = @('Error', 'Warning')
    ExcludeRules = @(
        # Console output is intentional: the installer and preview mode talk to the user.
        'PSAvoidUsingWriteHost'
        # The service runs unattended; -WhatIf is covered by the -Preview switch.
        'PSUseShouldProcessForStateChangingFunctions'
    )
}
