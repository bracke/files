with Files.Operations.Archives.Adding;
separate (Files.Operations.Archives.Pack_Selected)
function Collect_Inputs return Collect_Outcome is
   Top_Names : Archive_Name_Sets.Set;

   --  An archive entry's name is bounded only by the format's 16-bit
   --  name field, not by a volume.
   Entry_Limit : constant Hostkit.Fs.Leaf_Name_Limit := (Unit => Hostkit.Fs.Bytes, Most => 65_535);

   function Taken (Name : String) return Boolean is (Top_Names.Contains (Files.Text_Case.Fold_Case (Name)));

   --  The numbering a paste gives a name in use: "readme 2.txt", a plain
   --  folder's dots kept in its name.
   function Entry_For (Name : String; Is_Folder : Boolean) return String is
      Free : constant String :=
        Files.Leaf_Names.First_Free
          (Files.Name_Parts.Name_Stem (Name, Is_Folder), Files.Name_Parts.Name_Extension (Name, Is_Folder),
           Files.Leaf_Names.Spaced_Number'Access, Taken'Access, Entry_Limit);
   begin
      return (if Free = "" then Name else Free);
   end Entry_For;
begin
   if Into /= "" then
      Archive_Revision := To_Unbounded_String (Files.File_Identities.Revision (Into));
      --  It cannot hold itself.
      if (for some Item of Items =>
            Hostkit.Fs.Is_Same_Or_Inside (Into, To_String (Item.Full_Path)))
      then
         return Collection_Error;
      end if;
      --  What the archive holds keeps its names.
      declare
         Status : Zlib.Status_Code;
      begin
         for Name of Files.Operations.Archives.Adding.Top_Names (Into, Format, Status) loop
            Top_Names.Include (Files.Text_Case.Fold_Case (Name));
         end loop;
         if Status /= Zlib.Ok then
            return Unreadable_Archive;
         end if;
      end;
   end if;
   for Item of Items loop
      declare
         Name : constant String :=
           Entry_For (To_String (Item.Name), Item.Kind = Files.Types.Directory_Item);
      begin
         Top_Names.Include (Files.Text_Case.Fold_Case (Name));
         Collect (To_String (Item.Full_Path), Name);
      end;
   end loop;

   if Collection_Failed or else Input_Paths.Is_Empty then
      return Collection_Error;
   end if;
   --  The writer refuses such names (Writing.Write, for either format); the
   --  caller says why rather than failing the archive with the generic
   --  error.
   for Name of Entry_Names loop
      if not Files.Operations.Archives.Writing.Portable_Entry_Name (To_String (Name)) then
         return Unportable_Name;
      end if;
   end loop;
   return Collected;
end Collect_Inputs;
