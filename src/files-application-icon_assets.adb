with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;

with Files.IO.Capped_Files;
with Files.Icon_Themes;
with Files.Resources;
with Guikit.Draw;
with Guikit.File_Icons;
with Guikit.Glyph_Icons;
with Hostkit.Fs;

package body Files.Application.Icon_Assets is

   package Text_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => String,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   Max_Icon_Asset_Bytes : constant := 64 * 1024;

   function Valid_Icon_Id (Value : String) return Boolean is
   begin
      if Value'Length not in 1 .. 64 then
         return False;
      end if;

      for Item of Value loop
         if Item not in 'a' .. 'z' | '0' .. '9' | '-' | '_' then
            return False;
         end if;
      end loop;
      return True;
   end Valid_Icon_Id;

   function Valid_Theme_Name (Value : String) return Boolean is
     (Value = "" or else Files.Icon_Themes.Is_Name (Value));

   function Icons_Root return String is
     (Files.Resources.Share_Path ("files/icons"));

   --  Read one small icon definition byte-for-byte. Returns "" on any error
   --  and for a definition larger than Max_Icon_Asset_Bytes.
   function Read_File (Path : String) return String is
      use type Files.IO.Capped_Files.Read_Status;

      Status : Files.IO.Capped_Files.Read_Status;
      Text   : constant String :=
        Files.IO.Capped_Files.Read_Capped
          (Path, Max_Icon_Asset_Bytes, Files.IO.Capped_Files.Follow_Links, Status);
   begin
      return (if Status = Files.IO.Capped_Files.Read_Complete then Text else "");
   end Read_File;

   function Disk_Icon_Asset
     (Icon_Id    : String;
      Theme_Name : String)
      return String
   is
   begin
      if not Valid_Icon_Id (Icon_Id) or else not Valid_Theme_Name (Theme_Name) then
         return "";
      end if;

      declare
         Root : constant String := Icons_Root;
         Sub  : constant String :=
           (if Theme_Name = "" then "" else Files.Icon_Themes.Subdirectory (Files.Icon_Themes.Value (Theme_Name)));
         Folder : constant String := (if Sub = "" then Root else Hostkit.Fs.Join (Root, Sub));
      begin
         if Root = "" then
            return "";
         end if;
         return Read_File (Hostkit.Fs.Join (Folder, Icon_Id & ".icon"));
      end;
   end Disk_Icon_Asset;

   function Builtin_Icon_Asset
     (Icon_Id    : String;
      Theme_Name : String)
      return String
   is
      use type Files.Icon_Themes.Icon_Theme;

      LF : constant String := [1 => ASCII.LF];

      --  A page's folded corner is the border colour in a high-contrast theme.
      High_Contrast : constant Boolean :=
        Theme_Name /= "" and then Files.Icon_Themes.Value (Theme_Name) = Files.Icon_Themes.High_Contrast;

      --  One line of the definition.
      function L (Line : String) return String is (Line & LF);

      function Header (Grid : String) return String is
        (L ("files-icon-v1") & L ("name=" & Icon_Id) & L ("grid=" & Grid));
   begin
      if not Valid_Icon_Id (Icon_Id) or else not Valid_Theme_Name (Theme_Name) then
         return "";
      elsif Guikit.File_Icons.Definition (Icon_Id) /= "" then
         --  A file's or a folder's icon: the set every program that lists
         --  files draws, tagged as files' own .icon files are.
         return Guikit.File_Icons.Definition (Icon_Id, High_Contrast, Producer => "files-");
      elsif Icon_Id = "thumbnail" then
         return Header ("16")
           & L ("rect=1,1,14,14,border")
           & L ("rect=2,2,12,12,base")
           & L ("rect=3,3,10,7,accent")
           & L ("rect=4,8,4,2,border")
           & L ("rect=8,7,4,3,border")
           & L ("rect=3,12,10,1,muted");
      elsif Icon_Id = "saved-search" then
         --  A magnifying glass: its rim, then its handle.
         return Header ("64")
           & L ("rect=10,24,4,4,base")
           & L ("tri=44,26,42,35,38,26,base")
           & L ("tri=42,35,37,32,38,26,base")
           & L ("tri=42,35,35,42,37,32,base")
           & L ("tri=35,42,32,37,37,32,base")
           & L ("tri=35,42,26,44,32,37,base")
           & L ("tri=26,44,26,38,32,37,base")
           & L ("tri=26,44,17,42,26,38,base")
           & L ("tri=17,42,20,37,26,38,base")
           & L ("tri=17,42,10,35,20,37,base")
           & L ("tri=10,35,15,32,20,37,base")
           & L ("tri=10,35,8,26,15,32,base")
           & L ("tri=8,26,14,26,15,32,base")
           & L ("tri=8,26,10,17,14,26,base")
           & L ("tri=10,17,15,20,14,26,base")
           & L ("tri=10,17,17,10,15,20,base")
           & L ("tri=17,10,20,15,15,20,base")
           & L ("tri=17,10,26,8,20,15,base")
           & L ("tri=26,8,26,14,20,15,base")
           & L ("tri=26,8,35,10,26,14,base")
           & L ("tri=35,10,32,15,26,14,base")
           & L ("tri=35,10,42,17,32,15,base")
           & L ("tri=42,17,37,20,32,15,base")
           & L ("tri=42,17,44,26,37,20,base")
           & L ("tri=44,26,38,26,37,20,base")
           & L ("tri=37,41,41,37,56,52,base")
           & L ("tri=37,41,56,52,52,56,base");
      elsif Icon_Id = "toolbar-play" then
         return Header ("64")
           & L ("rect=18,14,3,36,border")
           & L ("tri=18,11,54,32,18,53,border");
      elsif Icon_Id = "toolbar-play-on" then
         return Header ("64")
           & L ("rect=8,13,48,4,border")
           & L ("rect=8,27,48,4,border")
           & L ("rect=8,41,22,4,border")
           & L ("tri=37,35,56,46,37,57,border");
      elsif Icon_Id = "toolbar-repeat" then
         return Header ("64")
           & L ("rect=12,15,32,5,border")
           & L ("tri=42,7,54,17,42,28,border")
           & L ("rect=12,15,5,16,border")
           & L ("rect=20,44,32,5,border")
           & L ("tri=22,36,10,46,22,57,border")
           & L ("rect=47,33,5,16,border");
      elsif Icon_Id = "toolbar-repeat-one" then
         return Header ("64")
           & L ("rect=12,15,32,5,border")
           & L ("tri=42,7,54,17,42,28,border")
           & L ("rect=12,15,5,16,border")
           & L ("rect=20,44,32,5,border")
           & L ("tri=22,36,10,46,22,57,border")
           & L ("rect=47,33,5,16,border")
           & L ("rect=30,24,5,16,border")
           & L ("rect=26,26,5,4,border");
      elsif Icon_Id = "toolbar-shuffle" then
         return Header ("64")
           & L ("rect=8,17,8,5,border")
           & L ("rect=8,42,8,5,border")
           & L ("tri=13,17,20,17,46,47,border")
           & L ("tri=13,17,46,47,39,47,border")
           & L ("tri=13,47,20,47,46,17,border")
           & L ("tri=13,47,46,17,39,17,border")
           & L ("rect=42,17,6,5,border")
           & L ("rect=42,42,6,5,border")
           & L ("tri=46,9,57,19,46,30,border")
           & L ("tri=46,34,57,45,46,55,border");
      elsif Icon_Id = "toolbar-subtitles" then
         return Header ("64")
           & L ("rect=8,13,48,4,border")
           & L ("rect=8,47,48,4,border")
           & L ("rect=8,17,4,30,border")
           & L ("rect=52,17,4,30,border")
           & L ("rect=17,30,18,4,border")
           & L ("rect=39,30,8,4,border")
           & L ("rect=17,38,8,4,border")
           & L ("rect=29,38,18,4,border");
      elsif Icon_Id = "toolbar-pause" then
         return Header ("64")
           & L ("rect=17,12,11,40,border")
           & L ("rect=36,12,11,40,border");
      elsif Icon_Id = "toolbar-volume" then
         return Header ("64")
           & L ("rect=8,24,12,16,border")
           & L ("tri=18,24,18,40,34,53,border")
           & L ("tri=18,24,34,11,34,53,border")
           & L ("rect=41,25,5,14,border")
           & L ("rect=51,18,5,28,border");
      elsif Icon_Id in "toolbar-home" | "toolbar-back" | "toolbar-forward" | "toolbar-parent"
                     | "toolbar-create" | "toolbar-delete" | "toolbar-open-outside" | "toolbar-full-screen"
                     | "toolbar-full-size" | "toolbar-print" | "toolbar-tree" | "toolbar-search-options"
                     | "toolbar-keep" | "toolbar-reset"
                     | "view-small" | "view-large" | "view-details"
      then
         --  A toolbar's glyph: the set every program with a toolbar draws.
         return Guikit.Glyph_Icons.Definition (Icon_Id, Producer => "files-");
      else
         return "";
      end if;
   end Builtin_Icon_Asset;

   --  The definition chosen per theme and icon, so a frame neither re-reads
   --  nor re-parses a file to decide between it and the compiled-in copy.
   Chosen : Text_Maps.Map;

   function Icon_Asset
     (Icon_Id    : String;
      Theme_Name : String)
      return String
   is
   begin
      if not Valid_Icon_Id (Icon_Id) or else not Valid_Theme_Name (Theme_Name) then
         return "";
      end if;

      declare
         Key      : constant String := Theme_Name & "|" & Icon_Id;
         Position : constant Text_Maps.Cursor := Chosen.Find (Key);
      begin
         if Text_Maps.Has_Element (Position) then
            return Text_Maps.Element (Position);
         end if;

         declare
            Disk : constant String := Disk_Icon_Asset (Icon_Id, Theme_Name);
            Text : constant String :=
              (if Disk /= "" and then Guikit.Draw.Parse_Icon_Asset (Disk).Valid
               then Disk
               else Builtin_Icon_Asset (Icon_Id, Theme_Name));
         begin
            Chosen.Insert (Key, Text);
            return Text;
         end;
      end;
   end Icon_Asset;

   procedure Register is
   begin
      Guikit.Draw.Set_Icon_Asset_Source (Icon_Asset'Access);
   end Register;

end Files.Application.Icon_Assets;
