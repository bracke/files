with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;

with Files.IO.Capped_Files;
with Files.Icon_Themes;
with Files.Resources;
with Guikit.Draw;
with Guikit.File_Icons;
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
      elsif Icon_Id = "toolbar-home" then
         return Header ("64")
           & L ("tri=32,8,6,32,6,39,border")
           & L ("tri=32,8,6,39,32,15,border")
           & L ("tri=32,8,58,32,58,39,border")
           & L ("tri=32,8,58,39,32,15,border")
           & L ("rect=13,33,5,22,border")
           & L ("rect=46,33,5,22,border")
           & L ("rect=13,50,38,5,border")
           & L ("rect=28,38,8,12,border");
      elsif Icon_Id = "toolbar-back" then
         return Header ("64")
           & L ("rect=14,29,40,6,border")
           & L ("tri=10,32,26,16,30,20,border")
           & L ("tri=10,32,30,20,14,36,border")
           & L ("tri=10,32,26,48,30,44,border")
           & L ("tri=10,32,30,44,14,28,border");
      elsif Icon_Id = "toolbar-forward" then
         return Header ("64")
           & L ("rect=10,29,40,6,border")
           & L ("tri=54,32,38,16,34,20,border")
           & L ("tri=54,32,34,20,50,36,border")
           & L ("tri=54,32,38,48,34,44,border")
           & L ("tri=54,32,34,44,50,28,border");
      elsif Icon_Id = "toolbar-parent" then
         return Header ("64")
           & L ("rect=29,14,6,40,border")
           & L ("tri=32,10,16,26,20,30,border")
           & L ("tri=32,10,20,30,36,14,border")
           & L ("tri=32,10,48,26,44,30,border")
           & L ("tri=32,10,44,30,28,14,border");
      elsif Icon_Id = "view-small" then
         return Header ("64")
           & L ("rect=8,12,8,8,border")
           & L ("rect=22,13,34,6,border")
           & L ("rect=8,28,8,8,border")
           & L ("rect=22,29,34,6,border")
           & L ("rect=8,44,8,8,border")
           & L ("rect=22,45,34,6,border");
      elsif Icon_Id = "view-large" then
         return Header ("64")
           & L ("rect=10,10,18,18,border")
           & L ("rect=36,10,18,18,border")
           & L ("rect=10,36,18,18,border")
           & L ("rect=36,36,18,18,border");
      elsif Icon_Id = "view-details" then
         return Header ("64")
           & L ("rect=8,10,48,8,border")
           & L ("rect=8,25,48,4,border")
           & L ("rect=8,36,48,4,border")
           & L ("rect=8,47,48,4,border");
      elsif Icon_Id = "toolbar-create" then
         return Header ("64")
           & L ("rect=29,12,6,40,border")
           & L ("rect=12,29,40,6,border");
      elsif Icon_Id = "toolbar-delete" then
         return Header ("64")
           & L ("rect=11,16,42,5,border")
           & L ("rect=25,9,14,4,border")
           & L ("rect=25,9,4,7,border")
           & L ("rect=35,9,4,7,border")
           & L ("rect=16,21,5,34,border")
           & L ("rect=43,21,5,34,border")
           & L ("rect=16,50,32,5,border")
           & L ("rect=26,28,4,17,border")
           & L ("rect=34,28,4,17,border");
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
