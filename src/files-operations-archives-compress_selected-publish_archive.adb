separate (Files.Operations.Archives.Compress_Selected)
function Publish_Archive
  (Stage, Staged, Output_Path : String; Status : Zlib.Status_Code)
   return Operation_Result
is
   --  What identifies the published archive, for its Undo.
   Identity, Tree_Revision : Unbounded_String;
begin
   if Status /= Zlib.Ok then
      --  Why zlib refused, for a report: the message stays general.
      Files.Diagnostics.Trace ("Files.Operations", "compress_status=" & Status'Image & ",archive=" & Output_Path);
   end if;
   if Status /= Zlib.Ok or else Archive_Work_Cancelled (Output_Path, Publishing)
     or else not Publish_Staged (Staged, Output_Path, Identity, Tree_Revision)
   then
      Discard_Stage (Stage);
      return Failed;
   end if;
   Discard_Stage (Stage);
   declare
      Undo : constant Undo_Outcome :=
        Record_Undo
          (Model, Files.Undo.History.Undo_Delete_Created,
           Published
             (Files.Undo.History.Undo_Item_Vectors.To_Vector
                ((From          => To_Unbounded_String (Output_Path),
                  Identity      => Identity,
                  Tree_Revision => Tree_Revision,
                  others        => <>), 1)),
           Redoable => False);
      --  What was left out: the special-files message names links too, so
      --  it covers a mix of both.
      Skipped_Key : constant String :=
        (if Others_Skipped > 0 then "error.compress.special_skipped"
         elsif Links_Skipped > 0 then "error.compress.links_skipped"
         else "");
   begin
      --  Reload so the new archive appears, and select it, saying what was
      --  left out, and that its Undo is missing, before the reload is
      --  scheduled (Reload_Saying), so a read in the background keeps it.
      --  Both said are two messages.
      return Reload_Saying
        (Model, Settings,
         (if Skipped_Key /= "" then Skipped_Key else Undo_Notice (Undo)),
         Select_Path => Output_Path,
         Notice_Key  => (if Skipped_Key /= "" then Undo_Notice (Undo) else ""));
   end;
end Publish_Archive;
