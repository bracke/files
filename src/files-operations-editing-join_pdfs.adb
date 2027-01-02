with Files.Localization;
with Files.Documents.Joining;
with Files.Items;
separate (Files.Operations.Editing)
function Join_PDFs
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model)
   return Operation_Result
is
   Failed_Key : constant String := "error.join.failed";
   Refusal    : constant Operation_Result := Creation_Refusal (Model, Failed_Key);
   Items      : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Selected_Items (Model);
   Paths      : Files.Types.String_Vectors.Vector;
begin
   if Refusal.Status /= Operation_Success then
      return Refusal;
   end if;
   for Item of Items loop
      if To_String (Item.Filetype) = "application/pdf" then
         Paths.Append (Item.Full_Path);
      end if;
   end loop;
   if Natural (Paths.Length) < 2 then
      return Failed (Model, Failed_Key);
   end if;
   declare
      First     : constant String := To_String (Paths.First_Element);
      Directory : constant String := Files.IO.Fs_Primitives.Parent_Directory (First);
      Stage     : constant String := Files.Jobs.Context.Create_Stage (Directory);
      Staged    : constant String := Hostkit.Fs.Join (Stage, "document.pdf");
      --  "report (joined).pdf" beside "report.pdf".
      Target    : constant String :=
        Hostkit.Fs.Join
          (Directory,
           Files.File_System.First_Free_Leaf
             (Directory,
              Files.Name_Parts.Name_Stem (Files.Name_Parts.Leaf_Of (First), False)
              & " (" & Files.Localization.Text ("name.joined") & ")",
              "pdf",
              Files.Leaf_Names.Numbered_Marker'Access, First => 0));
      Outcome   : Files.Documents.Joining.Outcome;
      Problem   : Files.Types.UString;
      Identity, Revision : Files.Types.UString;
      Published : Boolean := False;
   begin
      Files.Documents.Joining.Join
        (Paths, Staged, Stage, Files.Jobs.Context.Cancelled'Access, Outcome, Problem);
      case Outcome is
         when Files.Documents.Joining.Joined =>
            Published := not Files.Jobs.Context.Cancelled and then Publish_Staged (Staged, Target, Identity, Revision);
         when Files.Documents.Joining.Unreadable | Files.Documents.Joining.No_Such_Page
            | Files.Documents.Joining.Failed
            | Files.Documents.Joining.Stopped =>
            null;
      end case;
      Discard_Stage (Stage);
      if not Published then
         return
           Failed
             (Model,
              (if Length (Problem) > 0 then "error.join.unreadable" else Failed_Key), To_String (Problem));
      end if;
      declare
         Made : Files.Undo.History.Undo_Item_Vectors.Vector;
      begin
         Made.Append
           (Files.Undo.History.Undo_Item'
              (From          => To_Unbounded_String (Target),
               Identity      => Identity,
               Tree_Revision => Revision,
               others        => <>));
         return
           Reload_Saying
             (Model, Settings,
              Undo_Notice (Record_Undo (Model, Files.Undo.History.Undo_Delete_Created,
                                        Files.Operations.Undo_Recording.Published (Made),
                                        Redoable => False)),
              Select_Path => Target);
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
end Join_PDFs;
