with Ada.Real_Time;
with Files.Timing;
separate (Files.Refresh)
   procedure Run_Helper (Directory : String) is
      use type Files.UI_Types.Search_Scope;
      Work : Request;
      Done : Outcome;

      --  How often a new search's finds so far are published.
      Batch_Pause : constant Duration := 0.25;
      Published   : Files.Types.String_Sets.Set;
      Batches     : Natural := 0;
      Last_Batch  : Ada.Real_Time.Time := Ada.Real_Time.Clock;

      --  What of Found is in no batch yet.
      function Not_Published
        (Found : Files.Items.Item_Vectors.Vector) return Files.Items.Item_Vectors.Vector is
      begin
         return Rest : Files.Items.Item_Vectors.Vector do
            for Item of Found loop
               if not Published.Contains (To_String (Item.Full_Path)) then
                  Rest.Append (Item);
               end if;
            end loop;
         end return;
      end Not_Published;

      procedure Publish_Found (Found : Files.Items.Item_Vectors.Vector) is
         Batch : Files.Items.Item_Vectors.Vector;
      begin
         if Natural (Found.Length) = Natural (Published.Length)
           or else Files.Timing.Time_Since (Ada.Real_Time.Clock, Last_Batch) < Batch_Pause
         then
            return;
         end if;
         Batch := Not_Published (Found);
         Batches := Batches + 1;
         Publish_Batch (Directory, Batches, Batch);
         for Item of Batch loop
            Published.Include (To_String (Item.Full_Path));
         end loop;
         Last_Batch := Ada.Real_Time.Clock;
      end Publish_Found;

      --  A new search, published as it goes on.
      procedure Search is
         Found : constant Files.File_System.Search.Folder_Search_Result :=
           Search_View
             (To_String (Work.Root), To_String (Work.Query), Work.Searched, Work.Settings, Publish_Found'Access);
      begin
         Done.Success := Found.Success;
         Done.Error_Key := Found.Error_Key;
         Done.Signature := Work.Previous;
         if Found.Success then
            Done.Reloaded := True;
            Done.Items := Not_Published (Found.Items);
            Done.Notice := Found.Notice;
            Done.Looked_At := Found.Looked_At;
            Done.Signature := Found.Signature;
         end if;
      end Search;

      --  Results not searched for again: only what is shown is read.
      procedure Read_Shown is
         Classes : constant Files.File_Types.Classification := Files.Settings.Classification_Of (Work.Settings);
      begin
         for Path of Work.Shown loop
            declare
               Loaded : constant Files.File_System.Item_Load_Result :=
                 Files.File_System.Load_Item (To_String (Path), Classes);
            begin
               if Loaded.Success then
                  Done.Items.Append (Loaded.Item);
               end if;
            end;
         end loop;
         Done.Success := True;
         Done.Reloaded := True;
         Done.Signature := Work.Previous;
         Done.Notice := Work.Kept_Notice;
      end Read_Shown;

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         Write_Outcome (Stream, Done);
      end Write;
   begin
      Work := Read_Request (Hostkit.Fs.Join (Directory, Files.Jobs.Process.Request_File));
      if Work.New_Search then
         Search;
         Files.Jobs.Records.Publish_Result (Directory, Write'Access);
         return;
      elsif Work.Shown_Only then
         Read_Shown;
         Files.Jobs.Records.Publish_Result (Directory, Write'Access);
         return;
      end if;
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
         Done.Looked_At := Read.Looked_At;
         Done.Signature := Read.Signature;
         Done.Error_Key := Read.Error_Key;
         if Read.Reloaded and then not Work.Recent and then Work.Searched = Files.UI_Types.Filter_Here then
            Files.Job_Payloads.Fit_Thumbnails (Done.Items);
         end if;
      end;
      Files.Jobs.Records.Publish_Result (Directory, Write'Access);
   end Run_Helper;
