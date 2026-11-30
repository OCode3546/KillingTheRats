/*
 * KillingTheRats curated rules: narrow patterns with few false positives.
 *
 * Matches are reported as "Suspicious" (meta severity = "suspicious"): the
 * file needs a human look, it is not known malware. Every rule ends with
 * `not $self` so rule files (which contain the same words) never match.
 *
 * Add your own rules to the user rules folder (Settings → Detection → Open
 * rules folder), not here: this folder is replaced on update.
 */

rule KTR_Suspicious_Shell_Dropper
{
    meta:
        description = "Small shell script that decodes base64 into a temporary or shared folder and runs it"
        severity = "suspicious"

    strings:
        $shebang = "#!"
        $b64 = /base64[ \t]+(-d|-D|--decode)/
        $drop = /\/(private\/)?(var\/)?tmp\/|\/Users\/Shared\//
        $exec = /chmod[ \t]+(\+x|[0-7]{3,4})|\|[ \t]*(ba|z)?sh([ \t]|$)/
        $self = "condition:"

    condition:
        filesize < 64KB and $shebang at 0 and $b64 and $drop and $exec and not $self
}

rule KTR_Suspicious_Hidden_Encoded_PowerShell
{
    meta:
        description = "Small file that starts PowerShell hidden with a long encoded command"
        severity = "suspicious"

    strings:
        $ps = "powershell" nocase ascii wide
        $hidden = /-w(indowstyle)?[ \t]+h(idden)?[ \t]/ nocase ascii wide
        $enc = /[ \t]-e(c|nc|ncodedcommand)?[ \t]+[A-Za-z0-9+\/=]{40}/ nocase ascii wide
        $self = "condition:"

    condition:
        filesize < 256KB and $ps and $hidden and $enc and not $self
}

rule KTR_Suspicious_Fake_Password_Prompt
{
    meta:
        description = "Asks for the login password with a hidden AppleScript dialog (common in macOS stealers)"
        severity = "suspicious"

    strings:
        $osa = "osascript"
        $dialog = "display dialog" nocase
        $hidden = "hidden answer" nocase
        $password = "password" nocase
        $self = "condition:"

    condition:
        filesize < 20MB and $osa and $dialog and $hidden and $password and not $self
}
