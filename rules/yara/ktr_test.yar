/*
 * KillingTheRats self-test rule.
 *
 * Matches a harmless marker file ("Test YARA" in Settings and the tests write
 * it). The marker is stored as two halves that must sit side by side at the
 * very start of a file, so this rule file never matches itself.
 */
rule KTR_Test_Marker
{
    meta:
        description = "KillingTheRats YARA self-test marker (harmless)"
        threat_name = "YARA.KTR.TestMarker"

    strings:
        $a = "KTR-YARA-SELF"
        $b = "TEST-7f3a91c2"

    condition:
        filesize < 4KB and $a at 0 and $b at 13
}
