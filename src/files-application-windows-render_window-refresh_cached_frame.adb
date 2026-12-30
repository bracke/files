with Files.Rendering.Hit;
with Files.Rendering.Layouts;
with Glfw.Windows.Cursor_Shape;
with Files.Timing;
with Guikit.Layout;
separate (Files.Application.Windows.Render_Window)
   procedure Refresh_Cached_Frame
   is
      Hover_X  : constant Natural := Files.Application.Window_Policy.Scale_X (Cursor_X, Window_W, Width);
      Hover_Y  : constant Natural := Files.Application.Window_Policy.Scale_Coordinate (Cursor_Y, Window_H, Height);
      Line_Height : constant Positive := Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);
      Has_Hover_Now : constant Boolean :=
        Width > 0 and then Height > 0
        and then (Runtime.Handle.Pointer_Inside or else Runtime.Handle.Pointer_Placed)
        and then Files.Application.Window_Policy.Cursor_Is_Inside_Window (Cursor_X, Cursor_Y, Window_W, Window_H);
      Reordering_Now : constant Boolean :=
        Mouse_Down and then Runtime.Column_Reorder.Active and then Runtime.Column_Reorder.Started;
      Has_Drag_Now  : constant Boolean :=
        Mouse_Down
        and then Runtime.Drag_Source_Index /= 0
        and then Runtime.Handle.Drag_Moved;
      --  The command palette and the settings pane, merged over the frame
      --  by the window layer, own the pointer while shown: the frame under
      --  them is drawn with no hover or press.
      Window_Overlay_Up : constant Boolean :=
        Files.Model.Window_Overlay_Shown (Runtime.Model, Files.UI_Types.Command_Palette_Overlay)
        or else Files.Model.Window_Overlay_Shown (Runtime.Model, Files.UI_Types.Settings_Pane_Overlay)
        or else Files.Model.Window_Overlay_Shown (Runtime.Model, Files.UI_Types.Regexp_Helper_Overlay);
      Frame_Hover   : constant Boolean := Has_Hover_Now and then not Window_Overlay_Up;
      Has_Press_Now : constant Boolean := Mouse_Down and then Frame_Hover;
      --  The pointer's position is kept only where the frame reads it: under
      --  hover, or for the drag preview that follows it. Anywhere else (off
      --  the window, where X11 still reports it, or under the palette or
      --  settings pane) it is 0, so moving it there rebuilds nothing.
      Track_Pointer : constant Boolean := Frame_Hover or else Has_Drag_Now;

      --  Whether the pointer has rested for the tooltip: within a few
      --  pixels of where it stopped, unpressed, for Tooltip_Delay. A move
      --  past that or a press starts the wait again. Over the frame and the
      --  window overlays alike (the settings pane has a tooltip too).
      function Rested return Boolean is
         Now  : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
         Slop : constant Natural := Guikit.Layout.Scaled (Tooltip_Rest_Slop, Line_Height);
      begin
         if not Has_Hover_Now
           or else Mouse_Down
           or else abs (Integer (Hover_X) - Integer (Runtime.Rest_X)) > Slop
           or else abs (Integer (Hover_Y) - Integer (Runtime.Rest_Y)) > Slop
         then
            Runtime.Rest_X := Hover_X;
            Runtime.Rest_Y := Hover_Y;
            Runtime.Rest_Since := Now;
            return False;
         end if;
         return Files.Timing.Elapsed (Now, Runtime.Rest_Since, Tooltip_Delay);
      end Rested;

      Tooltip_Ready : constant Boolean := Rested;

      --  Show the left-right resize arrows while the pointer is over a
      --  details-header column edge (where a press begins a resize, the
      --  same hit test the click uses) or while a column is being resized;
      --  the arrow elsewhere. Worked out again only when the pointer moved.
      procedure Update_Pointer_Shape is
         Want : Boolean := Runtime.Column_Resize.Active;
      begin
         if not Want and then Frame_Hover then
            if Integer (Hover_X) = Runtime.Shape_X and then Integer (Hover_Y) = Runtime.Shape_Y then
               return;
            end if;
            declare
               Current : Files.Rendering.View_Snapshot renames Runtime.View.Snapshots (Runtime.View.Current_Slot);
               Layout  : constant Files.Rendering.Layout_Metrics :=
                 Files.Rendering.Layouts.Calculate_Layout (Current, Natural (Width), Natural (Height), Line_Height);
            begin
               Want := Files.Rendering.Hit.Details_Header_Separator_At
                 (Current, Layout, Hover_X, Hover_Y, Line_Height).Present;
            end;
         end if;
         Runtime.Shape_X := (if Frame_Hover then Integer (Hover_X) else -1);
         Runtime.Shape_Y := (if Frame_Hover then Integer (Hover_Y) else -1);
         if Want /= Runtime.Resize_Pointer then
            Runtime.Resize_Pointer := Want;
            Glfw.Windows.Cursor_Shape.Set
              (As_Window (Runtime.Handle),
               (if Want then Glfw.Windows.Cursor_Shape.Horizontal_Resize else Glfw.Windows.Cursor_Shape.Arrow));
         end if;
      end Update_Pointer_Shape;
      Inputs : constant Frame_Inputs :=
        (Width       => Natural (Width),
         Height      => Natural (Height),
         Line_Height => Line_Height,
         Pointer     =>
           (Hover_X         => (if Track_Pointer then Hover_X else 0),
            Hover_Y         => (if Track_Pointer then Hover_Y else 0),
            Has_Hover       => Frame_Hover,
            Pressed         => Has_Press_Now,
            Press_X         => (if Has_Press_Now then Runtime.Press_X else 0),
            Press_Y         => (if Has_Press_Now then Runtime.Press_Y else 0),
            --  The drag source and the marquee's rectangle, like the
            --  position, only while the frame draws them: a plain press on an
            --  item sets the drag source, which must not rebuild the frame.
            Dragging        => Has_Drag_Now,
            Drag_Item_Index => (if Has_Drag_Now then Runtime.Drag_Source_Index else 0),
            Marquee_Active  => Runtime.Marquee.Active,
            Marquee_X       => (if Runtime.Marquee.Active then Runtime.Marquee.Rect_X else 0),
            Marquee_Y       => (if Runtime.Marquee.Active then Runtime.Marquee.Rect_Y else 0),
            Marquee_W       => (if Runtime.Marquee.Active then Runtime.Marquee.Rect_W else 0),
            Marquee_H       => (if Runtime.Marquee.Active then Runtime.Marquee.Rect_H else 0),
            Tooltip_Ready   => Tooltip_Ready,
            Reordering      => Reordering_Now,
            Reorder_Column  =>
              (if Reordering_Now then Runtime.Column_Reorder.Target
               else Files.Preference_Types.Optional_Detail_Column'First)));
      Inputs_Match : constant Boolean :=
        Runtime.Frame_Cache_Valid and then Runtime.Cached_Inputs = Inputs;

      --  Rebuild the cached frame from Snapshot and record the input keys it
      --  was built for. Snapshot is an in-parameter (passed by reference, not
      --  copied here).
      procedure Rebuild_Frame (Snapshot : Files.Rendering.View_Snapshot) is
      begin
         Frame_Rebuilt := True;
         Runtime.Cached_Frame :=
           Files.Rendering.Build_Frame_Commands
             (Snapshot    => Snapshot,
              Build       => Runtime.View.Slot_Contents (Runtime.View.Current_Slot),
              Row_Texts   => Runtime.Row_Texts,
              Width       => Inputs.Width,
              Height      => Inputs.Height,
              Line_Height => Inputs.Line_Height,
              Pointer     => Inputs.Pointer);
         Runtime.Cached_Inputs := Inputs;
         Runtime.Frame_Cache_Valid := True;
         --  With the key and presented= traces, CI checks that the frame
         --  shown after a key is one drawn with the selection it moved to.
         --  The index is the one in the snapshot the frame was built from
         --  (Build_Snapshot copies Files.Model.Selection.Selected_Index into it, so
         --  the numbering is the selected= trace's), not the model's now:
         --  a frame rebuilt from a stale snapshot shows the stale index.
         declare
            Shown : constant String := Natural'Image (Snapshot.Primary_Selected_Visible_Index);
         begin
            Files.Diagnostics.Trace
              ("Files.Application.Windows", "drawn-selection=" & Shown (Shown'First + 1 .. Shown'Last));
         end;
         --  Where the first two items are drawn (their centres, in frame
         --  pixels), so CI can press, drag and double-click on them through
         --  the X server as a pointer would.
         if Files.Diagnostics.Tracing then
            declare
               Centres : Unbounded_String;
               Count   : Natural := 0;
               Layout  : constant Files.Rendering.Layout_Metrics :=
                 Files.Rendering.Layouts.Calculate_Layout (Snapshot, Inputs.Width, Inputs.Height, Inputs.Line_Height);
            begin
               for Cell of Files.Rendering.Layouts.Calculate_Item_Layout (Snapshot, Layout, Inputs.Line_Height) loop
                  if Cell.Visible_Index in 1 .. 2 and then Cell.Width > 0 and then Cell.Height > 0 then
                     Append
                       (Centres,
                        (if Count > 0 then ";" else "")
                        & Files.Text_Basics.Natural_Text (Cell.Visible_Index) & ':'
                        & Files.Text_Basics.Natural_Text (Cell.X + Cell.Width / 2) & ','
                        & Files.Text_Basics.Natural_Text (Cell.Y + Cell.Height / 2));
                     Count := Count + 1;
                  end if;
               end loop;
               Files.Diagnostics.Trace ("Files.Application.Windows", "item-centres=" & To_String (Centres));
            end;
         end if;
      end Rebuild_Frame;
   begin
      --  The window-layer overlays read the pointer unmasked: the settings
      --  pane draws its own hover.
      Overlay_Pointer :=
        (Hover_X       => Hover_X,
         Hover_Y       => Hover_Y,
         Has_Hover     => Has_Hover_Now,
         Tooltip_Ready => Tooltip_Ready,
         others        => <>);
      --  Build_Snapshot is O(items) with a sort and per-item work, so the
      --  snapshot is rebuilt only when the model, the snapshot settings or
      --  the minute moved since it was built -- here or by an input handler
      --  since the last frame (Refresh_Snapshot). The animations above
      --  (paste progress, marquee drag) bump the revision, or, for paste
      --  progress, make Refresh_Snapshot rebuild while it runs.
      Refresh_Snapshot (Runtime);
      declare
         Current : Files.Rendering.View_Snapshot renames Runtime.View.Snapshots (Runtime.View.Current_Slot);

         --  Whether Current draws as the drawn snapshot does. Two slots that
         --  hold one build's rows, patched to the same selection and rename
         --  revisions, hold equal rows by construction: their tens of
         --  thousands of rows are moved aside (in constant time, and back)
         --  rather than compared row by row on every header change.
         function Same_As_Drawn return Boolean is
            Drawn : Files.Rendering.View_Snapshot renames Runtime.View.Snapshots (Runtime.View.Drawn_Slot);
         begin
            if Runtime.View.Slot_Rows (Runtime.View.Current_Slot) /= Runtime.View.Slot_Rows (Runtime.View.Drawn_Slot)
              or else Current.Rows_Selection_Revision /= Drawn.Rows_Selection_Revision
              or else Current.Rows_Rename_Revision /= Drawn.Rows_Rename_Revision
            then
               return Current = Drawn;
            end if;
            declare
               Current_Items, Drawn_Items : Files.Rendering.Item_Snapshot_Vectors.Vector;
               Same : Boolean;
            begin
               Files.Rendering.Item_Snapshot_Vectors.Move (Current_Items, Current.Items);
               Files.Rendering.Item_Snapshot_Vectors.Move (Drawn_Items, Drawn.Items);
               Same := Current = Drawn;
               Files.Rendering.Item_Snapshot_Vectors.Move (Current.Items, Current_Items);
               Files.Rendering.Item_Snapshot_Vectors.Move (Drawn.Items, Drawn_Items);
               return Same;
            end;
         end Same_As_Drawn;
      begin
         if Runtime.View.Current_Slot = Runtime.View.Drawn_Slot then
            --  The snapshot is the one drawn last: reuse it in place -- no
            --  per-frame deep copy or deep compare (thumbnail pixels and
            --  all). Rebuild the frame only if a non-model input (size,
            --  hover, drag, marquee) changed.
            if not Inputs_Match then
               Rebuild_Frame (Current);
            end if;
         else
            --  A rebuilt snapshot: draw it unless it equals what is drawn.
            if not Inputs_Match or else not Same_As_Drawn then
               Rebuild_Frame (Current);
            end if;
            Runtime.View.Drawn_Slot := Runtime.View.Current_Slot;
         end if;
      end;
      Update_Pointer_Shape;
   end Refresh_Cached_Frame;
