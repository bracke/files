with Glfw.Windows.Drop;
with Hostkit.Drag_Out;

separate (Files.Application.Windows.Render_Window)
   --  Items dragged out of the window go on to another program: once the
   --  pointer, the button still down, leaves the window, the drag is the
   --  host's (Hostkit.Drag_Out), carrying the selection when the dragged
   --  item is in it and the item alone otherwise, until the button comes
   --  up. Where no drag can start the window keeps its own.
   procedure Hand_Drag_Out is
      use type Hostkit.Drag_Out.Outcome;
      Whole_W, Whole_H : Glfw.Size := 0;
      X : constant Glfw.Input.Mouse.Coordinate := Runtime.Handle.Last_Mouse_X;
      Y : constant Glfw.Input.Mouse.Coordinate := Runtime.Handle.Last_Mouse_Y;
   begin
      if not Mouse_Down or else Runtime.Drag_Source_Index = 0 or else not Runtime.Handle.Drag_Moved then
         return;
      end if;
      Glfw.Windows.Get_Size (As_Window (Runtime.Handle), Whole_W, Whole_H);
      if Files.Application.Window_Policy.Cursor_Is_Inside_Window (X, Y, Whole_W, Whole_H)
        or else not Hostkit.Drag_Out.Available
      then
         return;
      end if;
      declare
         Dragged  : constant String := To_String (Runtime.Drag_Source_Path);
         Selected : constant Files.Types.String_Vectors.Vector := Files.Model.Selection.Selected_Paths (Runtime.Model);
         Paths    : Hostkit.String_Vectors.Vector;
         Ended    : Hostkit.Drag_Out.Outcome;
      begin
         if Selected.Contains (To_Unbounded_String (Dragged)) then
            for Path of Files.Model.Selection.Outermost_Paths (Runtime.Model) loop
               Paths.Append (Path);
            end loop;
         elsif Dragged /= "" then
            Paths.Append (To_Unbounded_String (Dragged));
         end if;
         Ended := Hostkit.Drag_Out.Start (Glfw.Windows.Drop.Raw_Handle (As_Window (Runtime.Handle)), Paths, True);
         Files.Diagnostics.Trace ("Files.Application.Windows", "drag-out=" & Ended'Image);
         if Ended = Hostkit.Drag_Out.Not_Started then
            return;
         end if;
         --  The button came up over the other program: this window's drag is over.
         Runtime.Handle.Left_Mouse_Down := False;
         Runtime.Handle.Drag_Moved := False;
         Runtime.Drag_Source_Index := 0;
         Runtime.Deferred_Click_Pending := False;
         Mouse_Down := False;
         if Ended = Hostkit.Drag_Out.Moved then
            Files.Controller.Reread_If_Changed (Runtime.Model, Runtime.Settings);
         end if;
      end;
   end Hand_Drag_Out;
