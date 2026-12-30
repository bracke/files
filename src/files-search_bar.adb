package body Files.Search_Bar is

   function Choosing
     (Choice : Files.Filter_Terms.Choices;
      Which  : Menu;
      Option : Positive)
      return Files.Filter_Terms.Choices
   is
      Result : Files.Filter_Terms.Choices := Choice;
   begin
      case Which is
         when Place_Menu    => Result.Place := Files.Filter_Terms.Search_Place'Val (Option - 1);
         when Contents_Menu => Result.In_Contents := Option = 2;
         when Type_Menu     => Result.Kind := Files.Filter_Terms.Item_Type'Val (Option - 1);
         when Age_Menu      => Result.Age := Files.Filter_Terms.Age_Choice'Val (Option - 1);
         when Size_Menu     => Result.Size := Files.Filter_Terms.Size_Choice'Val (Option - 1);
      end case;
      return Result;
   end Choosing;

   function Option_Key (Which : Menu; Option : Positive) return String is
     (case Which is
         when Place_Menu    =>
           (case Files.Filter_Terms.Search_Place'Val (Option - 1) is
               when Files.Filter_Terms.This_Folder => "search.scope.here",
               when Files.Filter_Terms.Subfolders  => "search.place.subfolders",
               when Files.Filter_Terms.Home_Folder => "search.place.home"),
         when Contents_Menu => (if Option = 1 then "search.scope.names" else "search.scope.contents"),
         when Type_Menu     =>
           (case Files.Filter_Terms.Item_Type'Val (Option - 1) is
               when Files.Filter_Terms.Any_Type      => "search.type.any",
               when Files.Filter_Terms.Folder_Type   => "search.type.folders",
               when Files.Filter_Terms.File_Type     => "search.type.files",
               when Files.Filter_Terms.Image_Type    => "search.type.images",
               when Files.Filter_Terms.Audio_Type    => "search.type.audio",
               when Files.Filter_Terms.Video_Type    => "search.type.videos",
               when Files.Filter_Terms.Document_Type => "search.type.documents",
               when Files.Filter_Terms.Archive_Type  => "search.type.archives"),
         when Age_Menu      =>
           (case Files.Filter_Terms.Age_Choice'Val (Option - 1) is
               when Files.Filter_Terms.Any_Time     => "search.age.any",
               when Files.Filter_Terms.Today        => "search.age.today",
               when Files.Filter_Terms.Last_7_Days  => "search.age.week",
               when Files.Filter_Terms.Last_30_Days => "search.age.month",
               when Files.Filter_Terms.Last_Year    => "search.age.year"),
         when Size_Menu     =>
           (case Files.Filter_Terms.Size_Choice'Val (Option - 1) is
               when Files.Filter_Terms.Any_Size    => "search.size.any",
               when Files.Filter_Terms.Over_1_MB   => "search.size.over_1_mb",
               when Files.Filter_Terms.Over_10_MB  => "search.size.over_10_mb",
               when Files.Filter_Terms.Over_100_MB => "search.size.over_100_mb",
               when Files.Filter_Terms.Over_1_GB   => "search.size.over_1_gb"));

end Files.Search_Bar;
