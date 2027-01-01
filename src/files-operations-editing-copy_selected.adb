with Files.File_System;
with Files.Items;
with Files.Model.Recent;
with Files.Name_Parts;

separate (Files.Operations.Editing)
function Copy_Selected
  (Model     : in out Files.Model.Window_Model;
   Settings  : Files.Settings.Settings_Model;
   Error_Key : String;
   Into      : String;
   Marker    : not null access function (Attempt : Natural) return String)
   return Operation_Result
is
   Items     : constant Files.Items.Item_Vectors.Vector :=
     Files.Model.Selection.Selected_Items (Model);
   Directory : constant String := Files.Model.Current_Path (Model);

   First_Created : Unbounded_String;
   Created_Any   : Boolean := False;
   --  Created copies (From) and their sources (Forward).
   Progress      : Progressive_Undo :=
     (Kind => Files.Undo.History.Undo_Delete_Created, Create_Kind => Files.Undo.History.Create_Copy, Redoable => True,
      others => <>);

   --  Copy_Tree commits one selection at a time. If a later source
   --  fails, the earlier copies stay undoable; reload so they are not
   --  hidden by a stale model, and retain the failure after that reload
   --  clears errors.
   function Failed return Operation_Result is
   begin
      Finish_Failed_Undo (Model, Progress);
      return Batch_Failed
        (Model, Settings, Error_Key, Directory, Wrote_Some => not Progress.Items.Is_Empty);
   end Failed;
begin
   declare
      Refusal : constant Operation_Result := Creation_Refusal (Model, Error_Key);
   begin
      if Refusal.Status /= Operation_Success then
         return Refusal;
      end if;
   end;
   if Items.Is_Empty or else (Directory = "" and then not Files.Model.Recent.In_Recent_View (Model)) then
      return Failed;
   end if;

   --  Created only now: the background path above hands the work to a
   --  helper, and the handler below must cover a failed reservation.
   declare
      Copy_Batch : constant Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Create;
   begin
      for Item of Items loop
         exit when Files.Jobs.Context.Cancelled;
         declare
            Source : constant String := To_String (Item.Full_Path);
            --  Recent and search results can select paths from several
            --  folders; each duplicate belongs beside its source. A template's
            --  goes into the folder shown (Into).
            Destination_Directory : constant String :=
              (if Into = "" then Files.IO.Fs_Primitives.Parent_Directory (Source) else Into);
            Name   : constant String := To_String (Item.Name);
            --  A plain folder's dots are part of its name: "v1.2 (copy)".
            Is_Folder : constant Boolean := Item.Kind = Files.Types.Directory_Item;

            --  A directory-unique copy name, e.g. "report (copy).txt" or
            --  "report (copy 2).txt" when earlier choices already exist, as Marker
            --  tells them apart.
            Dest_Path : constant String :=
              Hostkit.Fs.Join
                (Destination_Directory,
                 Files.File_System.First_Free_Leaf
                   (Destination_Directory, Files.Name_Parts.Name_Stem (Name, Is_Folder),
                    Files.Name_Parts.Name_Extension (Name, Is_Folder), Marker));
            Identity, Revision : Files.Types.UString;
            Mutation  : constant Files.File_System.Mutation_Result :=
              Create_Entry (Progress.Create_Kind, Source, Dest_Path, Copy_Batch, Identity, Revision);
         begin
            if not Mutation.Success then
               return Failed;
            end if;

            Append_Created
              (Model, Progress,
               (From          => To_Unbounded_String (Dest_Path),
                Forward       => To_Unbounded_String (Source),
                Identity      => Identity,
                Tree_Revision => Revision,
                others        => <>));
            if not Created_Any then
               First_Created := To_Unbounded_String (Dest_Path);
               Created_Any := True;
            end if;
         end;
      end loop;
   end;
   declare
      Undo : constant Undo_Outcome := Finish_Undo (Model, Progress);
   begin
      if not Created_Any then
         return Failed;
      end if;

      --  Reload the active view; an ordinary folder selects the first copy.
      return Reload_Saying
        (Model, Settings, Undo_Notice (Undo), Select_Path => To_String (First_Created));
   end;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Operations");
      return Failed;
end Copy_Selected;
