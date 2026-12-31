with Files.Timing;
with Ada.Calendar;
with Guikit.Startup_Report;
with Files.Name_Parts;
with Hostkit.Mounts;
with System.Multiprocessors;
with Ada.Unchecked_Deallocation;
with Files.Text_Case;
with Files.File_System.Git_Marks;

separate (Files.File_System)
function Load_Directory_Filtered
  (Path     : String;
   Classes  : Files.File_Types.Classification;
   Options  : Files.Types.Listing_Options;
   Include  : access function
     (Name : String; Kind : Files.Types.Item_Kind) return Boolean;
   Generate_Thumbnails : Boolean := False;
   With_Signature      : Boolean := False)
   return Directory_Load_Result
is
   Items : Item_Vectors.Vector;
   Normalized_Path : Unbounded_String;
   --  Signing: Path's own entries are being read (not a volume trash's).
   Signature : Directory_Signature;
   Signing   : Boolean := False;
   Signed    : Boolean := True;
   --  Hidden entries not listed, as hidden files are not shown.
   Left_Out  : Natural := 0;
   Cached : Cache_Index :=
     Index_Thumbnail_Cache (Default_Thumbnail_Cache_Directory (Path));

   --  The Windows Recycle Bin: its folder holds $R items beside $I records,
   --  so the view lists the records' items under their original names
   --  instead of the folder's own entries (which are still what is signed).
   Recycle_Bin : constant Boolean :=
     Trash."=" (Trash.Trash_Backend_Of_Current_Environment, Trash.Trash_Windows_Recycle_Bin)
     and then Trash.Is_Trash_Files_Directory (Path);

   --  A freedesktop trash's files/ (the home trash's, with every volume's
   --  added below): its payloads are named for the trash ("notes.txt.2",
   --  a long name cut), so the view lists each under the name it had, as
   --  its .trashinfo records it, and its type and icon follow that name.
   --  Everything done to it still addresses the payload's own path.
   Trash_View : constant Boolean := not Recycle_Bin and then Trash.Is_Trash_Files_Directory (Path);

   --  Whether to look inside each subfolder, to show an empty one as
   --  empty: only in a background listing (the one that makes thumbnails
   --  too), and never on a network drive, where each look can wait on the
   --  network.
   Probe_Folders : constant Boolean := Generate_Thumbnails and then not Hostkit.Mounts.Is_Network_Path (Path);

   --  Whether Name is a file a file manager keeps its own notes on a folder
   --  in (Finder, Explorer, Dolphin), which nobody put there.
   function Is_Folder_Note (Name : String) return Boolean is
     (Files.Text_Case.To_Lower_Ascii (Name)
      in ".ds_store" | "._.ds_store" | ".localized" | ".directory" | "thumbs.db" | "desktop.ini");

   --  Whether the folder at Full holds nothing: no entry at all, hidden
   --  ones included, but for a file manager's own notes this listing would
   --  not show. A folder that cannot be read is not called empty.
   function Folder_Is_Empty (Full : String) return Boolean is
      Empty : Boolean := True;

      procedure Visit (Name : String; Stop : in out Boolean) is
      begin
         if Options.Show_Hidden
           or else not Is_Folder_Note (Name)
           or else not Entry_Is_Hidden (Name, Hostkit.Fs.Join (Full, Name))
         then
            Empty := False;
            Stop := True;
         end if;
      end Visit;
   begin
      Files.IO.Fs_Primitives.For_Each_Name (Full, Visit'Access);
      return Empty;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         return False;
   end Folder_Is_Empty;

   --  List the entry at Full under Name, Normalized_Path being its folder.
   procedure Add_Named (Name : String; Full : String);

   --  Make the thumbnails the listed images lack, several at a time: each
   --  is a whole image decode, and one after another a folder of photos
   --  took seconds. Raster images go to worker tasks; an SVG is drawn here,
   --  one at a time, since the font rasterizer it may use keeps its work
   --  in package state. In list order, so the first rows come first.
   procedure Generate_Missing_Thumbnails is
      type Index_Array is array (Positive range <>) of Positive;
      type Thumbnail_Array is array (Positive range <>) of Cached_Thumbnail;
      type Index_Access is access Index_Array;
      type Thumbnail_Access is access Thumbnail_Array;
      procedure Release is new Ada.Unchecked_Deallocation (Index_Array, Index_Access);
      procedure Release is new Ada.Unchecked_Deallocation (Thumbnail_Array, Thumbnail_Access);

      Cache : constant String := Default_Thumbnail_Cache_Directory (To_String (Normalized_Path));
      --  Every listed item without a thumbnail that is an image: which item,
      --  and what was made for it.
      Wanted : Index_Access := new Index_Array (1 .. Natural (Items.Length));
      Made   : Thumbnail_Access;
      Count  : Natural := 0;
      Generate_Here : constant Cache_Index := (Listed => False, Generate => True, others => <>);

      function Is_Drawing (Name : String) return Boolean is
        (Files.Text_Case.To_Lower_Ascii (Files.Name_Parts.Extension_Of (Name)) in "svg" | "svgz");

      --  Item Which's thumbnail, made now, into Made (Slot).
      procedure Make (Slot : Positive) is
         Item : constant Directory_Item := Items (Wanted (Slot));
         Full : constant String := To_String (Item.Full_Path);
      begin
         Made (Slot) :=
           Thumbnail_For_Item
             (Full, Item.Kind, To_String (Item.Filetype), To_String (Item.Name), To_String (Item.Icon_Id),
              Cache, Thumbnail_Path_For (Full, Cache), Generate_Here);
      end Make;

      --  The next raster image's slot for a worker, or 0 when none is left.
      protected Queue is
         procedure Take (Slot : out Natural);
      private
         Next : Positive := 1;
      end Queue;

      protected body Queue is
         procedure Take (Slot : out Natural) is
         begin
            Slot := 0;
            while Next <= Count loop
               if not Is_Drawing (To_String (Items (Wanted (Next)).Name)) then
                  Slot := Next;
                  Next := Next + 1;
                  return;
               end if;
               Next := Next + 1;
            end loop;
         end Take;
      end Queue;
   begin
      for Index in 1 .. Natural (Items.Length) loop
         declare
            Item : constant Directory_Item := Items (Index);
         begin
            if Item.Kind /= Files.Types.Directory_Item
              and then not Item.Thumbnail_Available
              and then Has_Thumbnail
                (Item.Kind, To_String (Item.Filetype), To_String (Item.Name), To_String (Item.Icon_Id))
            then
               Count := Count + 1;
               Wanted (Count) := Index;
            end if;
         end;
      end loop;
      if Count = 0 then
         Release (Wanted);
         return;
      end if;
      Made := new Thumbnail_Array (1 .. Count);
      --  Items is only read while the workers run: they write Made, each
      --  its own slots, and the items take it once they are done.
      declare
         Workers : constant Positive :=
           Positive'Max
             (1, Natural'Min (4, Natural'Min (Count, Natural (System.Multiprocessors.Number_Of_CPUs) - 1)));

         task type Worker with Storage_Size => 16 * 1024 * 1024;

         task body Worker is
            Slot : Natural;
         begin
            loop
               Queue.Take (Slot);
               exit when Slot = 0;
               begin
                  Make (Slot);
               exception
                  when Swallowed : others =>
                     Files.Diagnostics.Note (Swallowed, "Files.File_System");
               end;
            end loop;
         end Worker;

         Crew : array (1 .. Workers) of Worker;
         pragma Unreferenced (Crew);
      begin
         for Slot in 1 .. Count loop
            if Is_Drawing (To_String (Items (Wanted (Slot)).Name)) then
               Make (Slot);
            end if;
         end loop;
      end;
      for Slot in 1 .. Count loop
         if Made (Slot).Loaded then
            declare
               Item : Directory_Item renames Items.Reference (Wanted (Slot));
               Full : constant String := To_String (Item.Full_Path);
            begin
               Item.Thumbnail_Available := True;
               Item.Thumbnail_Path := To_Unbounded_String (Thumbnail_Path_For (Full, Cache));
               Item.Thumbnail_Width := Made (Slot).Width;
               Item.Thumbnail_Height := Made (Slot).Height;
               Item.Thumbnail_Pixels := Guikit.Shared_Bytes.To_Shared (Made (Slot).Pixels);
            end;
         end if;
      end loop;
      Release (Made);
      Release (Wanted);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         Release (Made);
         Release (Wanted);
   end Generate_Missing_Thumbnails;

   --  The name a trash payload at Full had, or Name when its record does
   --  not say (the macOS home trash keeps none).
   function Shown_Name (Name : String; Full : String) return String is
      Original : constant String := Trash.Trash_Original_Path (Full);
      Leaf     : constant String := (if Original = "" then "" else Files.Name_Parts.Leaf_Of (Original));
   begin
      return (if Leaf = "" then Name else Leaf);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         return Name;
   end Shown_Name;

   procedure Add_Entry (Name : String) is
   begin
      if Signing then
         begin
            Files.IO.Directory_States.Add_To_Signature (Signature, Name);
         exception
            when Swallowed : others =>
               --  As Directory_State: a partial signature is no signature.
               Files.Diagnostics.Note (Swallowed, "Files.File_System");
               Signed := False;
         end;
      end if;
      if not Recycle_Bin then
         declare
            Full : constant String := Hostkit.Fs.Join (To_String (Normalized_Path), Name);
         begin
            Add_Named ((if Trash_View then Shown_Name (Name, Full) else Name), Full);
         end;
      end if;
   end Add_Entry;

   procedure Add_Named (Name : String; Full : String) is
      --  Whether the entry passed the hidden and Include filters before
      --  anything failed; the handler lists only an entry the caller wants.
      Admitted : Boolean := False;
      Began    : constant Ada.Calendar.Time := Ada.Calendar.Clock;

      --  Name, in the start-up report, an entry that took long to read.
      procedure Note_Slow is
      begin
         if Files.Timing.Elapsed (Ada.Calendar.Clock, Began, 0.5) then
            Guikit.Startup_Report.Mark ("slow_entry=" & Full);
         end if;
      end Note_Slow;
   begin
      declare
         Hidden : constant Boolean := Entry_Is_Hidden (Name, Full);
      begin
         if Options.Show_Hidden or else not Hidden then
            declare
               Kind : constant Files.Types.Item_Kind := Kind_From_Path (Full);
            begin
               if Include = null or else Include (Name, Kind) then
                  Admitted := True;
                  declare
                     Item : Directory_Item :=
                       Item_For_Path (Full, Name, To_String (Normalized_Path), Kind, Classes, Cached, Hidden);
                  begin
                     if Probe_Folders
                       and then Kind = Files.Types.Directory_Item
                       and then To_String (Item.Icon_Id) = "folder"
                       and then Folder_Is_Empty (Full)
                     then
                        Item.Icon_Id := To_Unbounded_String ("folder-empty");
                     end if;
                     Items.Append (Item);
                  end;
               end if;
            end;
         elsif Include = null then
            Left_Out := Left_Out + 1;
         end if;
      end;
      Note_Slow;
   exception
      when Failure : others =>
         Note_Slow;
         --  A failure for one entry must not hide it, nor the folder: list the
         --  entry by name as an unknown item flagged with the same metadata
         --  error Item_For_Path records, so the user still sees it is there.
         --  One that failed before the filters ran is listed only by a plain
         --  listing, and only if it is not hidden.
         Files.Diagnostics.Note (Failure, "Files.File_System");
         begin
            if not Admitted then
               Admitted := Include = null
                 and then (Options.Show_Hidden or else not Entry_Is_Hidden (Name, Full));
            end if;
            if Admitted then
               Items.Append
                 (Directory_Item'(Name           => To_Unbounded_String (Name),
                                  Full_Path      => To_Unbounded_String (Full),
                                  Parent_Path    => Normalized_Path,
                                  Hidden         => Entry_Is_Hidden (Name, Full),
                                  Filetype       => To_Unbounded_String ("application/octet-stream"),
                                  Icon_Id        => To_Unbounded_String ("unknown"),
                                  Metadata_Error => True,
                                  Error_Key      => To_Unbounded_String ("error.metadata.read"),
                                  others         => <>));
            end if;
         exception
            when Fallback_Failure : others =>
               --  Out of memory or the like: the entry is lost, the folder is not.
               Files.Diagnostics.Note (Fallback_Failure, "Files.File_System");
         end;
   end Add_Named;
begin
   if not Files.IO.Fs_Primitives.Directory_Exists (Path) then
      return (Success => False, Path => To_Unbounded_String (Path),
              Items => Items, Error_Key => To_Unbounded_String (Files.IO.Errors.Directory_Load_Key), Signature => <>);
   end if;
   --  Listed without making thumbnails: those are made all together, after.
   Cached.Generate := False;
   Normalized_Path := To_Unbounded_String (Files.IO.Fs_Primitives.Full_Name (Path));
   Signature := (Path => Normalized_Path, Taken => True, Exists => True, others => <>);
   Signing := With_Signature;
   Guikit.Startup_Report.Mark ("folder_listing_started");
   Support.For_Each_Entry (Path, Add_Entry'Access);
   Guikit.Startup_Report.Mark ("folder_listed");
   Signing := False;
   --  Every fixed drive's Recycle Bin is one trash view, as in Explorer:
   --  each item under the name it had, its $R path its own.
   if Recycle_Bin then
      for Recycled of Hostkit.Trash.Recycle_Bin_Entries loop
         declare
            Item_Path : constant String := To_String (Recycled.Recycled_Path);
         begin
            Normalized_Path := To_Unbounded_String (Files.IO.Fs_Primitives.Parent_Directory (Item_Path));
            Add_Named (Files.Name_Parts.Leaf_Of (To_String (Recycled.Original_Path)), Item_Path);
         exception
            when Swallowed : others =>
               --  One unreadable record hides its item, not the bin.
               Files.Diagnostics.Note (Swallowed, "Files.File_System");
         end;
      end loop;
      Normalized_Path := To_Unbounded_String (Files.IO.Fs_Primitives.Full_Name (Path));
   --  The trash view is the home trash and every volume's trash together:
   --  an item trashed on a USB stick stays there, and is listed here.
   elsif Trash.Is_Trash_Files_Directory (Path) then
      for Items_Directory of Trash.Volume_Trash_Item_Directories loop
         declare
            Volume_Files : constant String := To_String (Items_Directory);
         begin
            Normalized_Path := To_Unbounded_String (Files.IO.Fs_Primitives.Full_Name (Volume_Files));
            Support.For_Each_Entry (Volume_Files, Add_Entry'Access);
         exception
            when Swallowed : others =>
               --  An unreadable volume trash hides its items, not the trash.
               Files.Diagnostics.Note (Swallowed, "Files.File_System");
         end;
      end loop;
      Normalized_Path := To_Unbounded_String (Files.IO.Fs_Primitives.Full_Name (Path));
   end if;
   Files.Item_Lists.Sort_Items (Items, Options.Sort_Field, Options.Sort_Ascending);
   if Generate_Thumbnails then
      Generate_Missing_Thumbnails;
   end if;
   --  Each item's git state, where the folder is in a work tree: in the
   --  background listing, as the empty folders are found.
   if Probe_Folders and then not Trash_View and then not Recycle_Bin then
      Files.File_System.Git_Marks.Mark (Items, To_String (Normalized_Path));
   end if;
   return (Success => True, Path => Normalized_Path,
           Items => Items, Error_Key => Null_Unbounded_String,
           Signature =>
             ((if With_Signature and then Signed then Signature
               else Unknown_Signature (To_String (Normalized_Path))) with delta Left_Out => Left_Out));
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      return (Success => False, Path => To_Unbounded_String (Path),
              Items => Items, Error_Key => To_Unbounded_String (Files.IO.Errors.Directory_Load_Key), Signature => <>);
end Load_Directory_Filtered;
