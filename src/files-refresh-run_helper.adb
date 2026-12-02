separate (Files.Refresh)
   procedure Run_Helper (Directory : String) is
      use type Files.UI_Types.Search_Scope;
      Work : Request;
      Done : Outcome;

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         Write_Outcome (Stream, Done);
      end Write;
   begin
      Work := Read_Request (Hostkit.Fs.Join (Directory, Files.Jobs.Process.Request_File));
      declare
         Read : constant View_Read :=
           Read_View
             (Root     => To_String (Work.Root),
              Query    => To_String (Work.Query),
              Searched => Work.Searched,
              Recent   => Work.Recent,
              Settings => Work.Settings,
              Previous => Work.Previous,
              Folder   => Load_If_Changed_Generating_Thumbnails,
              Force    => Work.Force);
      begin
         Done.Success := Read.Success;
         Done.Reloaded := Read.Reloaded;
         Done.Items := Read.Items;
         Done.Notice := Read.Notice;
         Done.Signature := Read.Signature;
         Done.Error_Key := Read.Error_Key;
         if Read.Reloaded and then not Work.Recent and then Work.Searched = Files.UI_Types.Filter_Here then
            Files.Job_Payloads.Fit_Thumbnails (Done.Items);
         end if;
      end;
      Files.Jobs.Records.Publish_Result (Directory, Write'Access);
   end Run_Helper;
