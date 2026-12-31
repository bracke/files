separate (Files.File_System)
--  Build a fully-classified directory item for a single filesystem entry.
--  Shared by directory loading and single-path stat so both populate size,
--  timestamps, permissions, ownership, thumbnails, and filetype extras
--  identically. Metadata failures are captured on the item rather than
--  raised, matching the per-entry behaviour of directory loading.
function Item_For_Path
  (Full        : String;
   Name        : String;
   Parent_Path : String;
   Entry_Kind  : Files.Types.Item_Kind;
   Classes     : Files.File_Types.Classification;
   Cached      : Cache_Index;
   Hidden      : Boolean)
   return Directory_Item
is
   --  Whether its permissions alone make it a program, as they do every file
   --  copied from a volume without permissions; Windows goes by the name.
   Permitted : constant Boolean :=
     Entry_Kind = Files.Types.Executable_Item and then Hostkit.Host.Current /= Hostkit.Host.Windows;
   --  What a file holds, where its name or permissions do not settle it.
   Content   : constant String :=
     (if Permitted or else Files.File_Types.Is_Presumed_Text (Classes, Entry_Kind, Name)
        or else Files.File_Types.Is_Ambiguous (Classes, Entry_Kind, Name)
      then Content_Info.Content_Filetype (Full, Runnable => Permitted) else "");
   --  One that holds no program is a file like any other; one that cannot be
   --  read stays what its permissions say.
   Kind      : constant Files.Types.Item_Kind :=
     (if Permitted and then Content not in "" | "application/x-executable" then Files.Types.Regular_File_Item
      else Entry_Kind);
   Filetype  : constant String :=
     (if Content /= "" and then Files.File_Types.Is_Presumed_Text (Classes, Kind, Name) then Content
      elsif Files.File_Types.Is_Ambiguous (Classes, Kind, Name)
        and then Files.File_Types.Told_Filetype (Name, Content) /= ""
      then Files.File_Types.Told_Filetype (Name, Content)
      else Files.File_Types.Detect_Filetype (Classes, Kind, Name));
   Icon_Id  : constant String := Files.File_Types.Icon_Id_For (Classes, Kind, Filetype);
   Thumbnail_Cache : constant String := Default_Thumbnail_Cache_Directory (Parent_Path);
   Thumbnail_Path  : constant String := Thumbnail_Path_For (Full, Thumbnail_Cache);
   Thumbnail : constant Cached_Thumbnail :=
     Thumbnail_For_Item
       (Full_Path       => Full,
        Kind            => Kind,
        Filetype        => Filetype,
        Name            => Name,
        Icon_Id         => Icon_Id,
        Cache_Directory => Thumbnail_Cache,
        Thumbnail_Path  => Thumbnail_Path,
        Cached          => Cached);
   Item : Directory_Item :=
     (Name        => To_Unbounded_String (Name),
      Full_Path   => To_Unbounded_String (Full),
      Parent_Path => To_Unbounded_String (Parent_Path),
      Hidden      => Hidden,
      Kind        => Kind,
      Filetype    => To_Unbounded_String (Filetype),
      Icon_Id     => To_Unbounded_String (Icon_Id),
      others      => <>);

   --  The item's metadata could not be read: the info pane says so.
   procedure Mark_Unreadable is
   begin
      Item.Metadata_Error := True;
      Item.Error_Key := To_Unbounded_String ("error.metadata.read");
   end Mark_Unreadable;
begin
   --  Filetype_Extra (folder item counts, document page/entry/line counts,
   --  symlink targets) is computed lazily for the selected item when the info
   --  pane needs it -- see Files.Refresh.Ensure_Selected_Item_Extra -- rather
   --  than here, where it would open every subfolder and read every document
   --  on load, making navigation slow. It stays empty at load time.
   begin
      if Kind /= Files.Types.Directory_Item then
         --  Ada.Directories.Size only answers for regular files (a link to
         --  one included); a FIFO, socket, device, dangling link or link to a
         --  directory raises. That is "no size", not a metadata failure, so
         --  it must not abort the times, mode and ownership read below.
         begin
            Item.Size := Long_Long_Integer (Files.IO.Fs_Primitives.Size (Full));
            Item.Size_Available := True;
         exception
            when Swallowed : others =>
               if Kind in Files.Types.File_Content_Kind then
                  raise;
               end if;
               Files.Diagnostics.Note (Swallowed, "Files.File_System");
         end;
         if Thumbnail.Loaded then
            Item.Thumbnail_Available := True;
            Item.Thumbnail_Path := To_Unbounded_String (Thumbnail_Path);
            Item.Thumbnail_Width := Thumbnail.Width;
            Item.Thumbnail_Height := Thumbnail.Height;
            Item.Thumbnail_Pixels := Guikit.Shared_Bytes.To_Shared (Thumbnail.Pixels);
         end if;
      end if;
      Item.Creation_Time :=
        Hostkit.Metadata.File_Creation_Time (Full, Item.Creation_Available);
      begin
         Item.Modified_Time := Files.IO.Fs_Primitives.Modification_Time (Full);
         Item.Modified_Available := True;
      exception
         when Swallowed : others =>
            --  Undated: a dangling link has no target to date, and a time
            --  Ada.Calendar cannot hold (before 1901 or past 2399: a file
            --  touched to 2400, a Windows FILETIME of 0) is no time to show.
            --  Neither keeps the mode and owner from being read below.
            Files.Diagnostics.Note (Swallowed, "Files.File_System");
      end;
      --  Mode first: the permission column is built out of what this returns.
      Hostkit.Metadata.File_Mode_And_Ownership
        (Full,
         Item.Mode_Bits, Item.Mode_Available,
         Item.Owner_Id, Item.Group_Id, Item.Ownership_Available);
      --  An entry that could be neither dated nor described (it vanished, or
      --  cannot be read at all) is a failed read; a link only dangles.
      if not Item.Modified_Available
        and then not Item.Mode_Available
        and then not Item.Ownership_Available
        and then Kind /= Files.Types.Symlink_Item
      then
         Mark_Unreadable;
         return Item;
      end if;
      Item.Permissions :=
        To_Unbounded_String
          (Permission_String
             (Full, Entry_Kind, Item.Mode_Bits,
              Item.Mode_Available and then Hostkit.Metadata.Mode_Bits_Are_Native));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         Mark_Unreadable;
   end;

   return Item;
end Item_For_Path;
