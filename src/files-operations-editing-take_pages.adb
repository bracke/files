with Files.Localization;
with Files.Documents.Joining;
with Files.Items;
separate (Files.Operations.Editing)
function Take_Pages
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Choice   : Files.Prompts.Page_Choice)
   return Operation_Result
is
   use type Files.Documents.Joining.Outcome;
   use type Files.Prompts.Page_Choice_Kind;

   Failed_Key : constant String := "error.pages.failed";
   Refusal    : constant Operation_Result := Creation_Refusal (Model, Failed_Key);
   Item       : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
   Source     : constant String := To_String (Item.Full_Path);
begin
   if Refusal.Status /= Operation_Success then
      return Refusal;
   elsif Choice.Kind = Files.Prompts.No_Pages or else not Files.Model.Selection.One_PDF_Selected (Model) then
      return Failed (Model, Failed_Key);
   end if;
   declare
      Directory : constant String := Files.IO.Fs_Primitives.Parent_Directory (Source);
      Stem      : constant String := Files.Name_Parts.Name_Stem (To_String (Item.Name), False);
      Stage     : constant String := Files.Jobs.Context.Create_Stage (Directory);
      Folder    : constant String := Hostkit.Fs.Join (Stage, "pages");
      Outcome   : Files.Documents.Joining.Outcome;
      Made      : Files.Types.String_Vectors.Vector;
      Target    : Files.Types.UString;
      Identity, Revision : Files.Types.UString;
      Published : Boolean := False;
   begin
      Files.IO.Fs_Primitives.Create_Directory (Folder);
      Files.Documents.Joining.Take
        (Source, Choice, Folder, Stem, Files.Jobs.Context.Cancelled'Access, Made, Outcome);
      if Outcome = Files.Documents.Joining.Joined and then not Files.Jobs.Context.Cancelled then
         --  One document is put beside the one it is of, several in a folder
         --  of their own there.
         declare
            Single : constant Boolean := Natural (Made.Length) = 1;
            First  : constant String := To_String (Made.First_Element);
         begin
            Target :=
              To_Unbounded_String
                (Hostkit.Fs.Join
                   (Directory,
                    Files.File_System.First_Free_Leaf
                      (Directory,
                       (if Single then Files.Name_Parts.Name_Stem (First, False)
                        else Stem & " (" & Files.Localization.Text ("name.pages") & ")"),
                       (if Single then "pdf" else ""),
                       Files.Leaf_Names.Numbered_Marker'Access, First => 0)));
            Published :=
              Publish_Staged
                ((if Single then Hostkit.Fs.Join (Folder, First) else Folder), To_String (Target),
                 Identity, Revision);
         end;
      end if;
      Discard_Stage (Stage);
      if not Published then
         return
           (case Outcome is
               when Files.Documents.Joining.Unreadable   => Failed (Model, "error.join.unreadable", Source),
               when Files.Documents.Joining.No_Such_Page => Failed (Model, "error.pages.none", Source),
               when Files.Documents.Joining.Joined | Files.Documents.Joining.Failed
                  | Files.Documents.Joining.Stopped      => Failed (Model, Failed_Key));
      end if;
      declare
         Entries : Files.Undo.History.Undo_Item_Vectors.Vector;
      begin
         Entries.Append
           (Files.Undo.History.Undo_Item'
              (From          => Target,
               Identity      => Identity,
               Tree_Revision => Revision,
               others        => <>));
         return
           Reload_Saying
             (Model, Settings,
              Undo_Notice (Record_Undo (Model, Files.Undo.History.Undo_Delete_Created,
                                        Files.Operations.Undo_Recording.Published (Entries),
                                        Redoable => False)),
              Select_Path => To_String (Target));
      end;
   exception
      when others =>
         Discard_Stage (Stage);
         raise;
   end;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Operations");
      return Failed (Model, Failed_Key);
end Take_Pages;
