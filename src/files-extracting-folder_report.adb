with Ada.Strings.Unbounded;
with Files.Localization;
with Files.Name_Parts;

package body Files.Extracting.Folder_Report is
   use Ada.Strings.Unbounded;

   function Start (Left, Right : String; Found : Files.Folder_Differences.Comparison) return String is
      use Files.Folder_Differences;
      Report : Unbounded_String;

      procedure Line (Text : String) is
      begin
         Append (Report, Text & ASCII.LF);
      end Line;

      --  The entries that differ so, under the heading Key gives; none, no heading.
      procedure Section (Kind : Difference; Key, Name : String) is
      begin
         if Count_Of (Found, Kind) > 0 then
            Line ("");
            Line ("## " & Files.Localization.Text (Key, "name", Name));
            Line ("");
            for Item of Found.Entries loop
               if Item.Kind = Kind then
                  Line ("- " & To_String (Item.Path));
               end if;
            end loop;
         end if;
      end Section;
   begin
      Line ("# " & Files.Localization.Text ("compare_folders.title"));
      Line ("");
      Line ("- " & Left);
      Line ("- " & Right);
      if not Found.Is_Whole then
         Line ("");
         Line ("*" & Files.Localization.Text ("prompt.sync.incomplete") & "*");
      end if;
      Section (Only_Left, "compare_folders.only_in", Files.Name_Parts.Leaf_Of (Left));
      Section (Only_Right, "compare_folders.only_in", Files.Name_Parts.Leaf_Of (Right));
      Section (Left_Newer, "compare_folders.newer_in", Files.Name_Parts.Leaf_Of (Left));
      Section (Right_Newer, "compare_folders.newer_in", Files.Name_Parts.Leaf_Of (Right));
      Section (Unclear, "compare_folders.unclear", "");
      return Holding (Report);
   end Start;

end Files.Extracting.Folder_Report;
