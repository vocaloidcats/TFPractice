// The game looks maps up by name in a list that mod maps do not get added to, and a server
// that cannot find its map picks a random one. Add this map just before each lookup.
namespace TFPractice
{
    void AddMapTo(TArray<FAssetData>&inout Maps)
    {
        FName Package("/TFPractice/DA_Map_TFPractice");
        for (FAssetData& Entry : Maps)
        {
            if (Entry.PackageName == Package)
                return;
        }

        TArray<FAssetData> Found;
        FTopLevelAssetPath MapClass(UDiscoveryMapDataAsset.Get());
        if (!AssetRegistry::GetAssetsByClass(MapClass, Found, true))
            return;
        for (FAssetData& Entry : Found)
        {
            if (Entry.PackageName == Package)
            {
                Maps.Add(Entry);
                Log("[TFPractice] Added to the map list.");
                return;
            }
        }
    }

    //@HookPrefix(UMapDatabaseSubsystem::GetMapByName)
    void BeforeGetMapByName(TArray<FAssetData>&inout ___AllMapAssetDatas)
    {
        AddMapTo(___AllMapAssetDatas);
    }

    //@HookPrefix(UMapDatabaseSubsystem::HasMapByName)
    void BeforeHasMapByName(TArray<FAssetData>&inout ___AllMapAssetDatas)
    {
        AddMapTo(___AllMapAssetDatas);
    }
}