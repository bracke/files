with Hostkit.Process;

separate (Files.File_System.Trash)
function Volume_Trash_For (Path : String) return String is
   Uid : Files.Types.Account_Id;

   --  Path's parent; "/" (or a drive root) is its own.
   function Parent_Of (Path : String) return String is
      Parent : constant String := Files.IO.Fs_Primitives.Parent_Directory (Path);
   begin
      return (if Parent = "" then Path else Parent);
   end Parent_Of;

   --  The device of Path, or of its nearest existing ancestor.
   function Device_Of (Start : String; Device : out Long_Long_Integer) return Boolean is
      Current : Unbounded_String := To_Unbounded_String (Start);
      Known   : Boolean;
   begin
      loop
         if Files.IO.Fs_Primitives.Directory_Exists (To_String (Current)) then
            Device := Hostkit.Metadata.Device_Id (To_String (Current), Known);
            return Known;
         end if;
         declare
            Up : constant String := Parent_Of (To_String (Current));
         begin
            exit when Up = To_String (Current);
            Current := To_Unbounded_String (Up);
         end;
      end loop;
      return False;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         return False;
   end Device_Of;

   --  Base, made usable: created owner-only, with files/ and info/ for a
   --  freedesktop trash (the Finder's keeps its items in Base itself).
   function Prepared (Base : String) return String is
   begin
      Files.IO.Private_Directories.Ensure (Base);
      if not Is_Finder_Volume_Trash (Base) then
         Files.IO.Private_Directories.Ensure (Hostkit.Fs.Join (Base, "files"));
         Files.IO.Private_Directories.Ensure (Trash_Info_Directory (Base));
      end if;
      return (if Valid_Volume_Trash_Base (Base) then Base else "");
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         return "";
   end Prepared;

   --  The top of Start's filesystem: its highest ancestor on Device, the
   --  device Start is on.
   function Volume_Top (Start : String; Device : Long_Long_Integer) return String is
      Top : Unbounded_String := To_Unbounded_String (Start);
   begin
      loop
         declare
            Up     : constant String := Parent_Of (To_String (Top));
            Above  : Long_Long_Integer;
            Known  : Boolean;
         begin
            exit when Up = To_String (Top);
            Above := Hostkit.Metadata.Device_Id (Up, Known);
            exit when not Known or else Above /= Device;
            Top := To_Unbounded_String (Up);
         end;
      end loop;
      return To_String (Top);
   end Volume_Top;

   Item_Device, Home_Device : Long_Long_Integer;
begin
   if not Volume_Trash_Supported
     or else not Hostkit.Process.Current_User_Account (Uid)
     or else not Device_Of (Files.IO.Fs_Primitives.Parent_Directory (Path), Item_Device)
     or else not Device_Of (Trash_Base_Path, Home_Device)
     or else Item_Device = Home_Device
   then
      return "";
   end if;

   declare
      Top : constant Unbounded_String :=
        To_Unbounded_String (Volume_Top (Files.IO.Fs_Primitives.Parent_Directory (Path), Item_Device));
      Id  : constant String := Files.Types.Account_Image (Uid);
   begin

      --  A network mount gets its own trash too: the home trash's would copy
      --  the whole item across the network (a rename on the share is what
      --  the user expects), and the trash view lists it with the others.
      declare
         Shared : constant String := Hostkit.Fs.Join (To_String (Top), ".Trash");
         Finder : constant String := Hostkit.Fs.Join (To_String (Top), ".Trashes");
         Chosen : Unbounded_String;
      begin
         --  The Finder's layout, where the home trash is ~/.Trash: the
         --  volume's root-owned, sticky .Trashes (the system makes it) holds
         --  a folder per user, its items directly in it, as the Finder lists
         --  and empties them. No .Trashes the system made, or one that is
         --  not safe, and the item is copied to the home trash as before:
         --  a freedesktop trash there would be one the Finder never shows.
         if Trash_Backend_Of_Current_Environment = Trash_Macos_Home then
            if Safe_Trash_Parent (Finder, Shared => True)
              and then Safe_Trash_Parent (To_String (Top), Shared => False)
            then
               Chosen := To_Unbounded_String (Prepared (Hostkit.Fs.Join (Finder, Id)));
            end if;
            return To_String (Chosen);
         end if;
         --  Checked before anything is made in it: an untrusted .Trash is
         --  not used at all, as the specification says.
         if Safe_Trash_Parent (Shared, Shared => True)
           and then Safe_Trash_Parent (To_String (Top), Shared => False)
         then
            Chosen := To_Unbounded_String (Prepared (Hostkit.Fs.Join (Shared, Id)));
         end if;
         if Length (Chosen) = 0 and then Safe_Trash_Parent (To_String (Top), Shared => False) then
            Chosen := To_Unbounded_String (Prepared (Hostkit.Fs.Join (To_String (Top), ".Trash-" & Id)));
         end if;
         return To_String (Chosen);
      end;
   end;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      return "";
end Volume_Trash_For;
