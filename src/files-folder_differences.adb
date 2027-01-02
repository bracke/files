package body Files.Folder_Differences is

   function Count_Of (Found : Comparison; Kind : Difference) return Natural is
     ([for Item of Found.Entries => (if Item.Kind = Kind then 1 else 0)]'Reduce ("+", 0));

   function Copied_Count (Found : Comparison; Way : Direction) return Natural is
     ([for Kind in Difference => (if Is_Copied (Kind, Way) then Count_Of (Found, Kind) else 0)]'Reduce ("+", 0));

end Files.Folder_Differences;
