with Files.Application.Zoom_Ranges;
separate (Files.Application.Windows)
   procedure Answer_Zoom_Requests (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is
      use type Files.Preference_Types.View_Mode;
      Asked : Files.Application.Zoom_Ranges.Zoom_Request;

      procedure Answer (Runtime : in out Runtime_Window) is
      begin
         if Asked.Window = Runtime.Key and then Asked.View = Files.Model.View_Mode_Of (Runtime.Model) then
            Gestures.Set_Shown_Zoom (Runtime, Asked.Percent, Snap => False);
         end if;
      end Answer;
   begin
      while Files.Application.Zoom_Ranges.Next (Asked) loop
         For_Each_Window (Runtime_Windows, Answer'Access);
      end loop;
   end Answer_Zoom_Requests;
