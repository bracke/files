separate (Files.Operations.Editing.Commit_Rename)
procedure Carry_Out is
   package Index_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type => String, Element_Type => Positive, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");
   package Index_Vectors is new Ada.Containers.Vectors (Positive, Positive);

   --  The targets, one moved aside with its scratch path as its old one.
   Work    : Files.Model.Rename.Target_Vectors.Vector := Targets;
   --  Whether the names are matched without regard to case.
   Folding : constant Boolean :=
     Hostkit.Fs.Folds_Name_Case
       (Files.IO.Fs_Primitives.Parent_Directory (To_String (Targets.First_Element.Old_Full_Path)));
   --  Each target not renamed yet, by the path it still holds.
   Holders : Index_Maps.Map;
   Waiting : array (Targets.First_Index .. Targets.Last_Index) of Boolean := [others => False];

   function Key (Path : String) return String is
     (if Folding then Files.Text_Case.Fold_Case (Path) else Path);

   --  The target that holds the name Index is to get, or 0.
   function Holder_Of_New (Index : Positive) return Natural is
      Parent : constant String := Files.IO.Fs_Primitives.Parent_Directory (To_String (Targets (Index).Old_Full_Path));
      Found  : constant Index_Maps.Cursor :=
        Holders.Find (Key (Hostkit.Fs.Join (Parent, To_String (Targets (Index).New_Name))));
   begin
      return (if Index_Maps.Has_Element (Found) and then Index_Maps.Element (Found) /= Index
              then Index_Maps.Element (Found) else 0);
   end Holder_Of_New;

   --  Move a target to a free scratch name in its folder, so its own name is
   --  free. One that cannot be stays, and the rename to its name is refused.
   procedure Set_Aside (Index : Positive) is
      Old_Path  : constant String := To_String (Work (Index).Old_Full_Path);
      Directory : constant String := Files.IO.Fs_Primitives.Parent_Directory (Old_Path);
      Leaf      : constant String := To_String (Work (Index).Old_Name);
      Is_Folder : constant Boolean := Files.IO.Fs_Primitives.Is_Plain_Directory (Old_Path);

      --  Named as a case-only rename's scratch name is: found by the name
      --  the user knows, should it ever be left there.
      function Marker (Attempt : Natural) return String is (Files.Leaf_Names.Counted_Marker ("renaming", Attempt));

      Scratch : constant String :=
        Hostkit.Fs.Join
          (Directory,
           Files.File_System.First_Free_Leaf
             (Directory,
              Files.Name_Parts.Name_Stem (Leaf, Is_Folder),
              Files.Name_Parts.Name_Extension (Leaf, Is_Folder),
              Marker'Access));
      Left_At : Unbounded_String;
      Why     : Files.File_System.Rename_Failure;
   begin
      if Files.File_System.Rename_Item (Old_Path, Scratch, Left_At, Why).Success then
         Work (Index).Old_Full_Path := To_Unbounded_String (Scratch);
         --  Verified: the scratch name is empty again when it is recorded.
         Renamed.Append
           (Files.Undo.History.Recorded_Item'
              (Item       =>
                 (From     => To_Unbounded_String (Scratch),
                  To       => Targets (Index).Old_Full_Path,
                  Identity => To_Unbounded_String (Files.File_Identities.Token (Scratch)),
                  others   => <>),
               Provenance => Files.Undo.History.Verified));
      end if;
   exception
      when Refused : others =>
         Files.Diagnostics.Note (Refused, "Files.Operations");
   end Set_Aside;

   --  A target moved aside that did not get its new name goes back to its
   --  own; when that was taken meanwhile, the user is told where it is.
   procedure Put_Back (Index : Positive) is
      Scratch : constant Unbounded_String := Work (Index).Old_Full_Path;
      Left_At : Unbounded_String;
      Why     : Files.File_System.Rename_Failure;
   begin
      if Files.IO.Fs_Primitives.Entry_Is_Absent (To_String (Scratch)) then
         return;
      elsif Files.File_System.Rename_Item
              (To_String (Scratch), To_String (Targets (Index).Old_Full_Path), Left_At, Why).Success
      then
         for Place in reverse Renamed.First_Index .. Renamed.Last_Index loop
            if Renamed (Place).Item.From = Scratch then
               Renamed.Delete (Place);
               exit;
            end if;
         end loop;
      else
         Outcomes (Index).Reload := True;
         Outcomes (Index).Error_Key := To_Unbounded_String (Files.File_System.Rename_Stranded_Key);
         Outcomes (Index).Error_Path := Scratch;
         Outcomes (Index).Reason := Stranded;
      end if;
   end Put_Back;

   procedure Rename_One (Index : Positive) is
   begin
      Outcomes (Index) := Rename_Target (Work (Index));
      if Outcomes (Index).Has_Undo then
         Renamed.Append
           (Files.Undo.History.Recorded_Item'
              (Item => Outcomes (Index).Undo, Provenance => Files.Undo.History.Published));
      elsif not Outcomes (Index).Succeeded
        and then Work (Index).Old_Full_Path /= Targets (Index).Old_Full_Path
      then
         Put_Back (Index);
      end if;
   end Rename_One;

   --  Index's name is its own no longer, or it keeps it for good.
   procedure Release (Index : Positive) is
   begin
      Holders.Exclude (Key (To_String (Targets (Index).Old_Full_Path)));
   end Release;

   --  Rename First, after every target its new name waits for in turn.
   procedure Follow (First : Positive) is
      Chain : Index_Vectors.Vector;
   begin
      Chain.Append (First);
      Waiting (First) := True;
      while not Chain.Is_Empty loop
         declare
            Index  : constant Positive := Chain.Last_Element;
            Holder : constant Natural := Holder_Of_New (Index);
         begin
            if Holder /= 0 and then not Waiting (Holder) then
               Chain.Append (Holder);
               Waiting (Holder) := True;
            else
               if Holder /= 0 then
                  --  Round again to one that waits for this: it steps aside.
                  Set_Aside (Holder);
                  Release (Holder);
               end if;
               Rename_One (Index);
               Release (Index);
               Chain.Delete_Last;
            end if;
         end;
      end loop;
   end Follow;
begin
   for Index in Targets.First_Index .. Targets.Last_Index loop
      Holders.Include (Key (To_String (Targets (Index).Old_Full_Path)), Index);
   end loop;
   for Index in Targets.First_Index .. Targets.Last_Index loop
      if not Waiting (Index) then
         Follow (Index);
      end if;
   end loop;
end Carry_Out;
