separate (Files.Application.Windows)
   procedure Handle_All_Accessibility_Requests
     (Runtime_Windows : in out Runtime_Window_Vectors.Vector)
   is
      Waiting : Addressed_Request_Vectors.Vector;
      Item    : Addressed_Request;
      Window  : Guikit.Accessibility.Window_Id;
   begin
      while Guikit.Accessibility.Session.Next_Request (Window, Item.Request) loop
         Item.Window := Files.Application.Window_Key (Window);
         Files.Diagnostics.Trace
           ("Files.Application.Windows",
            --  A developer trace: field=value pairs, no prose.
            "kind=" & A11y.Hosts.Request_Kind'Image (Item.Request.Kind) & ',' & "node=" & Item.Request.Node'Image
            & ',' & "window=" & Item.Window'Image);
         Waiting.Append (Item);
      end loop;
      Answer_Accessibility_Requests (Runtime_Windows, Waiting, Perform_Accessibility_Request'Access);
      Answer_Zoom_Requests (Runtime_Windows);
   end Handle_All_Accessibility_Requests;
