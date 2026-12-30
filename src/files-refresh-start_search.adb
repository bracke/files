separate (Files.Refresh)
function Start_Search
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Scope    : Files.UI_Types.Tree_Search_Scope) return Files.Operation_Results.Operation_Result
is
   Job   : Files.Jobs.Process.Session;
   Query : constant String := Files.Model.Filtering.Query (Model);
   Work  : constant Request :=
     (Root             => To_Unbounded_String (Files.Model.Current_Path (Model)),
      Context_Revision => Files.Model.Listing_Revision (Model),
      Settings         => Settings,
      Previous         => Files.Model.Directory_Signature_Of (Model),
      Recent           => False,
      Force            => True,
      Searched         => Scope,
      Query            => To_Unbounded_String (Query),
      New_Search       => True,
      others           => <>);

   procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
   begin
      Write_Request (Stream, Work);
   end Write;
begin
   Cancel (Model);
   Files.Jobs.Process.Reserve (Job);
   Files.Jobs.Process.Launch_With_Request (Job, Files.Jobs.Helper_Modes.Refresh, Write'Access);
   Started_Count := (if Started_Count = Natural'Last then 0 else Started_Count + 1);
   Reinstall_Listing
     (Model, Files.Items.Item_Vectors.Empty_Vector, Files.Model.Directory_Signature_Of (Model),
      Searched    => Scope,
      Query       => Query,
      New_Results => True,
      Show_Hidden => Settings.Show_Hidden_Files);
   Files.Model.Jobs.Set_Background_Refresh (Model, Job);
   Files.Model.Filtering.Note_Search_Running (Model);
   return (Status => Files.Operation_Results.Operation_Success, Path => Work.Root, others => <>);
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Refresh");
      Files.Model.Set_Error (Model, "error.search.failed");
      return (Status    => Files.Operation_Results.Operation_Failed,
              Error_Key => To_Unbounded_String ("error.search.failed"), others => <>);
end Start_Search;
