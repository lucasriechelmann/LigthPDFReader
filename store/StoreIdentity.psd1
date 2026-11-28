# Package identity for the Microsoft Store build (read by tools/Package-Msix.ps1).
# Values from Partner Center (reserved name "Light PDF Free"):
#   your app -> Product management -> Product identity
# These are public (they're in every installed package), not secrets.
@{
    # Package/Identity/Name, e.g. 12345LucasRiechelmannRamos.LightPdf
    IdentityName         = '57690riechelmann.LightPDFFree'
    # Package/Identity/Publisher, e.g. CN=1A2B3C4D-....
    Publisher            = 'CN=21841552-6393-4C5E-9634-142A607F4B05'
    # Package/Properties/PublisherDisplayName
    PublisherDisplayName = 'riechelmann'
    # The reserved app name: must match Partner Center exactly (Store listing and Start menu name)
    DisplayName          = 'Light PDF Free'
    # Package Family Name from Partner Center; the build checks it against Name + Publisher
    PackageFamilyName    = '57690riechelmann.LightPDFFree_gvpnmk4ykwk7y'
    # Store ID (e.g. 9N...), for links and the "Get it from Microsoft" badge
    StoreId              = '9NGK1F0MLH6K'
}
