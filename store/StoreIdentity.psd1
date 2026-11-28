# Package identity for the Microsoft Store build (read by tools/Package-Msix.ps1).
# Replace the placeholders with the values from Partner Center:
#   your app -> Product management -> Product identity
# These are public (they're in every installed package), not secrets.
@{
    # Package/Identity/Name, e.g. 12345LucasRiechelmannRamos.LightPdf
    IdentityName         = 'LightPdf.LocalTest'
    # Package/Identity/Publisher, e.g. CN=1A2B3C4D-....
    Publisher            = 'CN=LightPdf Local Test'
    # Package/Properties/PublisherDisplayName
    PublisherDisplayName = 'Lucas Riechelmann Ramos'
    # The reserved app name: must match Partner Center exactly (Store listing and Start menu name)
    DisplayName          = 'LightPdf'
    # Package Family Name from Partner Center; the build checks it against Name + Publisher. Empty = local test.
    PackageFamilyName    = ''
    # Store ID (e.g. 9N...), for links and the "Get it from Microsoft" badge
    StoreId              = ''
}
