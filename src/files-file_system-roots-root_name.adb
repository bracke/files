with Files.Name_Parts;

separate (Files.File_System.Roots)
function Root_Name (Path : String; Kind : Root_Kind) return String is
begin
   case Kind is
      when Root_Filesystem | Root_Home | Root_Current =>
         return "";
      when Root_Mount | Root_User_Mount | Root_Favorite | Root_Search =>
         return Files.Name_Parts.Leaf_Of (Path);
      when Root_Network_Mount =>
         --  A mapped drive ("Z:\") has no leaf: it goes by its letter.
         return (if Files.Name_Parts.Leaf_Of (Path) = "" then Path else Files.Name_Parts.Leaf_Of (Path));
      when Root_Windows_Drive =>
         return Path;
   end case;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      return Path;
end Root_Name;
