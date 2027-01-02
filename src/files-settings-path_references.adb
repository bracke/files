with Ada.Real_Time;
with Ada.Strings.Unbounded;

with Files.Timing;

with Hostkit.Fs;

package body Files.Settings.Path_References is

   use all type Files.Text_Case.Path_Folding;
   use Ada.Strings.Unbounded;

   package Fold_Answers is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Boolean,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  What the volume said of a path lately. Asking is a system call
   --  (pathconf), and matching one path against the stored ones asks of every
   --  one of them: loading settings with many labels made a number of calls
   --  that grows with the square of the labels, which ran past CI's time on
   --  an Intel Mac. An answer is kept for a moment, as the mount table is.
   protected Fold_Cache is
      procedure Look_Up (Path : String; Known : out Boolean; Answer : out Boolean);
      procedure Remember (Path : String; Answer : Boolean);
   private
      Answers : Fold_Answers.Map;
      Since   : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end Fold_Cache;

   protected body Fold_Cache is
      procedure Look_Up (Path : String; Known : out Boolean; Answer : out Boolean) is
         Position : Fold_Answers.Cursor;
      begin
         --  Kept for two seconds, so a volume mounted at a known path since
         --  is asked again.
         if Files.Timing.Elapsed (Ada.Real_Time.Clock, Since, Ada.Real_Time.Seconds (2)) then
            Answers.Clear;
            Since := Ada.Real_Time.Clock;
         end if;
         Position := Answers.Find (Path);
         Known := Fold_Answers.Has_Element (Position);
         Answer := Known and then Fold_Answers.Element (Position);
      end Look_Up;

      procedure Remember (Path : String; Answer : Boolean) is
      begin
         if Natural (Answers.Length) >= 16_384 then
            Answers.Clear;
         end if;
         Answers.Include (Path, Answer);
      end Remember;
   end Fold_Cache;

   --  Whether Path's volume folds name case, from Fold_Cache when it was
   --  asked lately.
   function Volume_Folds (Path : String) return Boolean is
      Known  : Boolean;
      Answer : Boolean;
   begin
      Fold_Cache.Look_Up (Path, Known, Answer);
      if not Known then
         Answer := Hostkit.Fs.Folds_Name_Case (Path);
         Fold_Cache.Remember (Path, Answer);
      end if;
      return Answer;
   end Volume_Folds;

   --  Whether Path is matched without regard to case: on every path where
   --  the host's volumes fold names (Windows), where its own volume does
   --  on macOS. A decision of Path's alone, so a path is keyed alike
   --  wherever it is met.
   function Folds (Path : String) return Boolean is
     (Folds_Paths or else (Asks_Volume and then Volume_Folds (Path)));

   --  The form a path is matched in: folded where it folds (Folds), so two
   --  spellings of one path are one entry.
   function Key (Path : String) return String is
     (if Folds (Path) then Files.Text_Case.Fold_Case (Path) else Path);

   function Folding_In (Directory : String) return Files.Text_Case.Path_Folding is
     (if Folds_Paths then Match_Folded
      elsif not Asks_Volume then Match_Exactly
      elsif Directory = "" then Ask_Each_Path
      elsif Volume_Folds (Directory) then Match_Folded
      else Match_Exactly);

   --  The form a path asked of Index is matched in, by the index's folding:
   --  only Ask_Each_Path asks the path's volume.
   function Asked_Key (Index : Path_Index; Path : String) return String is
     (case Index.Folding is
         when Ask_Each_Path => Key (Path),
         when Match_Exactly => (if Folds_Paths then Files.Text_Case.Fold_Case (Path) else Path),
         when Match_Folded  => Files.Text_Case.Fold_Case (Path));

   --  Whether the stored Existing is the path Path, whose Key the caller
   --  worked out once as Path_Key: a scan keys each stored path, never the
   --  one it looks for again.
   function Matches (Existing : String; Path : String; Path_Key : String) return Boolean is
     (Existing = Path or else Key (Existing) = Path_Key);

   --  Whether Paths holds Path, by Matches.
   function Holds (Paths : String_Vectors.Vector; Path : String) return Boolean is
      Path_Key : constant String := Key (Path);
   begin
      return (for some Existing of Paths => Matches (To_String (Existing), Path, Path_Key));
   end Holds;

   function Is_Favorite
     (Settings : Settings_Model;
      Path     : String)
      return Boolean is
   begin
      if not Persistent_Path_Is_Valid (Path) then
         return False;
      end if;
      return Holds (Settings.Paths.Favorites, Path);
   end Is_Favorite;

   function Favorite_Paths
     (Settings : Settings_Model)
      return String_Vectors.Vector is (Settings.Paths.Favorites);

   function Path_Labels
     (Settings : Settings_Model)
      return Path_Label_Vectors.Vector is (Settings.Paths.Labels);

   function Same_Favorites
     (Settings  : Settings_Model;
      Favorites : String_Vectors.Vector)
      return Boolean is (String_Vectors."=" (Settings.Paths.Favorites, Favorites));

   function Same_Labels
     (Settings : Settings_Model;
      Labels   : Path_Label_Vectors.Vector)
      return Boolean is (Path_Label_Vectors."=" (Settings.Paths.Labels, Labels));

   function Path_Stamp (Settings : Settings_Model) return Natural is (Settings.Paths.Stamp);

   procedure Toggle_Favorite_Path
     (Settings : in out Settings_Model;
      Path     : String)
   is
      Path_Key : Unbounded_String;
   begin
      Restamp (Settings.Paths);
      if not Persistent_Path_Is_Valid (Path) then
         return;
      end if;
      --  Favorites never repeat (Add_Favorite), so one entry is all there is.
      Path_Key := To_Unbounded_String (Key (Path));
      for Index in Settings.Paths.Favorites.First_Index .. Settings.Paths.Favorites.Last_Index loop
         if Matches (To_String (Settings.Paths.Favorites.Element (Index)), Path, To_String (Path_Key)) then
            Settings.Paths.Favorites.Delete (Index);
            return;
         end if;
      end loop;
      Settings.Paths.Favorites.Append (To_Unbounded_String (Path));
   end Toggle_Favorite_Path;

   function Toggled_Favorites
     (Settings : Settings_Model;
      Paths    : String_Vectors.Vector)
      return Settings_Model
   is
      Updated       : Settings_Model := Settings;
      All_Favorited : Boolean := True;
   begin
      if Natural (Paths.Length) = 1 then
         if Length (Paths.First_Element) > 0 then
            Toggle_Favorite_Path (Updated, To_String (Paths.First_Element));
         end if;
         return Updated;
      end if;
      for Path of Paths loop
         if Length (Path) > 0 and then not Is_Favorite (Updated, To_String (Path)) then
            All_Favorited := False;
         end if;
      end loop;
      --  Toggle only what differs from the group's target, so the items
      --  already right are left alone.
      for Path of Paths loop
         if Length (Path) > 0 and then Is_Favorite (Updated, To_String (Path)) = All_Favorited then
            Toggle_Favorite_Path (Updated, To_String (Path));
         end if;
      end loop;
      return Updated;
   end Toggled_Favorites;

   procedure Add_Favorite
     (Settings : in out Settings_Model;
      Path     : String) is
   begin
      Restamp (Settings.Paths);
      if Persistent_Path_Is_Valid (Path) and then not Holds (Settings.Paths.Favorites, Path) then
         Settings.Paths.Favorites.Append (To_Unbounded_String (Path));
      end if;
   end Add_Favorite;

   --  Whether a loader's index of Stored_Length stored entries is whole:
   --  Known_Length says so already, or does once Rebuild has indexed them
   --  all again (a first call, or one after a clearing removed one). Not
   --  whole means two stored entries match one path already: the caller's
   --  scan then decides, and the index is dropped.
   function Index_Is_Whole
     (Known_Length  : not null access function return Natural;
      Stored_Length : Natural;
      Rebuild       : not null access procedure)
      return Boolean is
   begin
      if Known_Length.all /= Stored_Length then
         Rebuild.all;
      end if;
      return Known_Length.all = Stored_Length;
   end Index_Is_Whole;

   procedure Load_Favorite
     (Settings : in out Settings_Model;
      Loader   : in out Path_Loader;
      Path     : String)
   is
      function Known_Length return Natural is (Natural (Loader.Favorites.Length));

      procedure Rebuild is
      begin
         Loader.Favorites.Clear;
         for Existing of Settings.Paths.Favorites loop
            Loader.Favorites.Include (Key (To_String (Existing)));
         end loop;
      end Rebuild;
   begin
      Restamp (Settings.Paths);
      if not Persistent_Path_Is_Valid (Path) then
         return;
      elsif not Index_Is_Whole (Known_Length'Access, Natural (Settings.Paths.Favorites.Length), Rebuild'Access) then
         Add_Favorite (Settings, Path);
         Loader.Favorites.Clear;
         return;
      end if;
      declare
         Matched : constant String := Key (Path);
      begin
         if not Loader.Favorites.Contains (Matched) then
            Loader.Favorites.Insert (Matched);
            Settings.Paths.Favorites.Append (To_Unbounded_String (Path));
         end if;
      end;
   end Load_Favorite;

   procedure Add_Recent
     (Settings : in out Settings_Model;
      Path     : String) is
   begin
      if Persistent_Path_Is_Valid (Path)
        and then Natural (Settings.Paths.Recent.Length) < Max_Recent_Items
        and then not Holds (Settings.Paths.Recent, Path)
      then
         Settings.Paths.Recent.Append (To_Unbounded_String (Path));
      end if;
   end Add_Recent;

   function Recent_Paths
     (Settings : Settings_Model)
      return String_Vectors.Vector is
   begin
      return Settings.Paths.Recent;
   end Recent_Paths;

   function Recent_Folders
     (Settings : Settings_Model;
      Count    : Natural)
      return String_Vectors.Vector is separate;

   procedure Note_Recent
     (Settings : in out Settings_Model;
      Path     : String)
 is separate;

   procedure Clear_Recent
     (Settings : in out Settings_Model) is
   begin
      Settings.Paths.Recent.Clear;
   end Clear_Recent;

   function Label_Of
     (Settings : Settings_Model;
      Path     : String)
      return Files.Preference_Types.Color_Label is
   begin
      if not Persistent_Path_Is_Valid (Path) then
         return Files.Preference_Types.No_Label;
      end if;
      declare
         Path_Key : constant String := Key (Path);
      begin
         for Entry_Value of Settings.Paths.Labels loop
            if Matches (To_String (Entry_Value.Path), Path, Path_Key) then
               return Entry_Value.Label;
            end if;
         end loop;
      end;
      return Files.Preference_Types.No_Label;
   end Label_Of;

   procedure Set_Label
     (Settings : in out Settings_Model;
      Path     : String;
      Label    : Files.Preference_Types.Color_Label)
 is separate;

   procedure Set_Labels
     (Settings : in out Settings_Model;
      Paths    : String_Vectors.Vector;
      Label    : Files.Preference_Types.Color_Label)
 is separate;

   --  The first entry of a path stands for it, as Set_Label finds it.
   procedure Index_Labels (Settings : Settings_Model; Known : in out Label_Position_Maps.Map) is
   begin
      Known.Clear;
      for Index in Settings.Paths.Labels.First_Index .. Settings.Paths.Labels.Last_Index loop
         declare
            Existing : constant String := Key (To_String (Settings.Paths.Labels (Index).Path));
         begin
            if not Known.Contains (Existing) then
               Known.Insert (Existing, Index);
            end if;
         end;
      end loop;
   end Index_Labels;

   procedure Load_Label
     (Settings : in out Settings_Model;
      Loader   : in out Path_Loader;
      Path     : String;
      Label    : Files.Preference_Types.Color_Label)
   is
      use type Files.Preference_Types.Color_Label;
      Known   : Label_Position_Maps.Map renames Loader.Labels;
      Matched : constant String := Key (Path);
      Place   : Label_Position_Maps.Cursor;

      function Known_Length return Natural is (Natural (Known.Length));

      procedure Rebuild is
      begin
         Index_Labels (Settings, Known);
      end Rebuild;
   begin
      Restamp (Settings.Paths);
      if not Persistent_Path_Is_Valid (Path) then
         return;
      elsif not Index_Is_Whole (Known_Length'Access, Natural (Settings.Paths.Labels.Length), Rebuild'Access)
        or else Label = Files.Preference_Types.No_Label
      then
         --  Clearing removes an entry, which the index then no longer
         --  accounts for: Set_Label's scan does it, and the index is rebuilt.
         Set_Label (Settings, Path, Label);
         Known.Clear;
         return;
      end if;
      Place := Known.Find (Matched);
      if Label_Position_Maps.Has_Element (Place) then
         Settings.Paths.Labels.Replace_Element
           (Label_Position_Maps.Element (Place),
            (Settings.Paths.Labels (Label_Position_Maps.Element (Place)) with delta
               Path => To_Unbounded_String (Path), Label => Label));
      else
         Settings.Paths.Labels.Append
           (Path_Label'(Path => To_Unbounded_String (Path), Label => Label, others => <>));
         Known.Insert (Matched, Settings.Paths.Labels.Last_Index);
      end if;
   end Load_Label;

   procedure Load_Note
     (Settings : in out Settings_Model;
      Loader   : in out Path_Loader;
      Path     : String;
      Note     : String)
   is
      use type Files.Preference_Types.Color_Label;
      Known : Label_Position_Maps.Map renames Loader.Labels;
      Place : Label_Position_Maps.Cursor;

      function Known_Length return Natural is (Natural (Known.Length));
   begin
      Restamp (Settings.Paths);
      if not Persistent_Path_Is_Valid (Path) or else (Note /= "" and then not Note_Is_Valid (Note)) then
         return;
      end if;
      declare
         procedure Rebuild is
         begin
            Index_Labels (Settings, Known);
         end Rebuild;

         Ignored : constant Boolean :=
           Index_Is_Whole (Known_Length'Access, Natural (Settings.Paths.Labels.Length), Rebuild'Access);
         pragma Unreferenced (Ignored);
      begin
         Place := Known.Find (Key (Path));
      end;
      if not Label_Position_Maps.Has_Element (Place) then
         if Note /= "" then
            Settings.Paths.Labels.Append
              (Path_Label'(Path   => To_Unbounded_String (Path),
                           Note   => To_Unbounded_String (Note),
                           others => <>));
            Known.Insert (Key (Path), Settings.Paths.Labels.Last_Index);
         end if;
         return;
      end if;
      declare
         Index : constant Positive := Label_Position_Maps.Element (Place);
      begin
         if Note = "" and then Settings.Paths.Labels (Index).Label = Files.Preference_Types.No_Label then
            --  The others move up: the index is built again when it is asked.
            Settings.Paths.Labels.Delete (Index);
            Known.Clear;
         else
            Settings.Paths.Labels (Index).Note := To_Unbounded_String (Note);
         end if;
      end;
   end Load_Note;

   function Can_Keep_Note (Text : String) return Boolean renames Note_Is_Valid;

   procedure Set_Notes
     (Settings : in out Settings_Model;
      Paths    : String_Vectors.Vector;
      Note     : String)
   is
      Loader : Path_Loader;
   begin
      for Path of Paths loop
         Load_Note (Settings, Loader, To_String (Path), Note);
      end loop;
   end Set_Notes;

   function Index_Paths
     (Settings : Settings_Model;
      Folding  : Files.Text_Case.Path_Folding)
      return Path_Index
   is
      Result : Path_Index;
   begin
      Result.Folding := Folding;
      --  Every stored favorite is valid and none repeats (Add_Favorite,
      --  Toggle_Favorite_Path, Follow_Path_Moves). Is_Favorite and
      --  Label_Of take the first stored label, so keep the first of a path's.
      --  A stored path is keyed by the rule the asked paths are (Asked_Key),
      --  not by its own volume's: a folder's rows include its mount points,
      --  whose volume may decide otherwise than the folder's, and matching
      --  needs both sides in one form.
      for Existing of Settings.Paths.Favorites loop
         Result.Favorites.Include (Asked_Key (Result, To_String (Existing)));
      end loop;
      for Entry_Value of Settings.Paths.Labels loop
         declare
            Path  : constant String := To_String (Entry_Value.Path);
            Keyed : constant String := Asked_Key (Result, Path);
         begin
            if Persistent_Path_Is_Valid (Path) and then not Result.Labels.Contains (Keyed) then
               Result.Labels.Insert (Keyed, Entry_Value.Label);
               if Length (Entry_Value.Note) > 0 then
                  Result.Notes.Insert (Keyed, To_String (Entry_Value.Note));
               end if;
            end if;
         end;
      end loop;
      return Result;
   end Index_Paths;

   function Is_Favorite
     (Index : Path_Index;
      Path  : String)
      return Boolean is
   begin
      return Persistent_Path_Is_Valid (Path) and then Index.Favorites.Contains (Asked_Key (Index, Path));
   end Is_Favorite;

   function Label_Of
     (Index : Path_Index;
      Path  : String)
      return Files.Preference_Types.Color_Label
   is
      Found : Path_Label_Maps.Cursor;
   begin
      if not Persistent_Path_Is_Valid (Path) then
         return Files.Preference_Types.No_Label;
      end if;
      Found := Index.Labels.Find (Asked_Key (Index, Path));
      if Path_Label_Maps.Has_Element (Found) then
         return Path_Label_Maps.Element (Found);
      end if;
      return Files.Preference_Types.No_Label;
   end Label_Of;

   function Note_Of (Index : Path_Index; Path : String) return String is
   begin
      if not Index.Notes.Is_Empty and then Persistent_Path_Is_Valid (Path) then
         declare
            Found : constant Path_Note_Maps.Cursor := Index.Notes.Find (Asked_Key (Index, Path));
         begin
            if Path_Note_Maps.Has_Element (Found) then
               return Path_Note_Maps.Element (Found);
            end if;
         end;
      end if;
      return "";
   end Note_Of;

   procedure Follow_Path_Moves
     (Settings : in out Settings_Model;
      Moves    : Files.Types.Path_Move_Vectors.Vector;
      Changed  : out Boolean) is separate;

end Files.Settings.Path_References;
