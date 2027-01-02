with Files.Operations.Replacing;
separate (Files.Operations.Archives.Pack_Selected)
function Replace_Archive (Stage, Staged : String; Status : Zlib.Status_Code) return Operation_Result is
   Before : constant String := Files.File_Identities.Revision (Into);
   Undo   : Undo_Outcome;
   Done   : Files.File_System.Mutation_Result;

   --  The archive is as it was, and Key says why.
   function Refused (Key : String) return Operation_Result is
   begin
      Discard_Stage (Stage);
      return Failed (Model, Key, Into);
   end Refused;
begin
   if Status /= Zlib.Ok then
      Files.Diagnostics.Trace ("Files.Operations", "add_to_archive_status=" & Status'Image & ",archive=" & Into);
      return
        Refused
          (case Status is
              when Zlib.Password_Required | Zlib.Invalid_Password => "error.add_archive.protected",
              when Zlib.Unsupported_Method => "error.add_archive.unsupported",
              when others => Failure_Key);
   elsif Archive_Work_Cancelled (Into, Publishing)
     --  Changed by someone else while it was read.
     or else Before = "" or else Before /= To_String (Archive_Revision)
   then
      return Refused (Failure_Key);
   end if;
   Done := Files.Operations.Replacing.Put_In_Place (Model, Staged, Into, Undo);
   Discard_Stage (Stage);
   if not Done.Success then
      Reload_With_Error (Model, Settings, Failure_Key, Into, Notice_Key => Undo_Notice (Undo));
      return Make_Result (Operation_Failed, Failure_Key, Into);
   end if;
   return Reload_Saying
     (Model, Settings,
      (if Skipped_Key /= "" then Skipped_Key else Undo_Notice (Undo)),
      Select_Path => Into,
      Notice_Key  => (if Skipped_Key /= "" then Undo_Notice (Undo) else ""));
end Replace_Archive;
