with Files.Rendering.Layouts;
separate (Files.Application.Windows)
   procedure Fire_Key
     (Runtime   : in out Runtime_Window;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set;
      Consumed  : out Boolean;
      Repeated  : Boolean := False)
   is

      function Tree_Page_Rows return Natural
      is
         Frame_W : Glfw.Size := 0;
         Frame_H : Glfw.Size := 0;
      begin
         --  The tree scrolls its highlight into view whenever it has the
         --  keyboard, in the side panel as in the destination picker.
         if not Files.Model.Tree_Panel.Pick_Is_Active (Runtime.Model)
           and then not Files.Model.Tree_Panel.Has_Keyboard (Runtime.Model)
         then
            return 0;
         end if;

         Frame_W := Geometry_Of (Runtime).Frame_W;
         Frame_H := Geometry_Of (Runtime).Frame_H;
         if Frame_W = 0 or else Frame_H = 0 then
            return 0;
         end if;

         declare
            Line_Height : constant Positive :=
              Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size);

            function Capacity_For
              (Snapshot : Files.Rendering.View_Snapshot)
               return Natural
            is
               Layout : constant Files.Rendering.Layout_Metrics :=
                 Files.Rendering.Layouts.Calculate_Layout
                   (Snapshot, Natural (Frame_W), Natural (Frame_H), Line_Height);
               Tree : constant Files.Rendering.Layouts.Tree_Panel_Layout :=
                 Files.Rendering.Layouts.Calculate_Tree_Panel_Layout
                   (Snapshot, Layout, Line_Height);
            begin
               return Files.Rendering.Layouts.Tree_Row_Capacity (Snapshot, Tree);
            end Capacity_For;
         begin
            --  Key repeats arrive between frames; the current snapshot is
            --  rebuilt only when the model or settings moved since, rather
            --  than paying the O(items) rebuild on every keystroke.
            Refresh_Snapshot (Runtime);
            return Capacity_For (Runtime.View.Snapshots (Runtime.View.Current_Slot));
         end;
      end Tree_Page_Rows;
   begin
      Consumed := False;
      if Runtime.Handle = null then
         return;
      end if;

      --  The grid's columns and page rows as drawn now, which the arrow
      --  keys move the selection by.
      Refresh_Selection_Grid_Columns (Runtime);
      declare
         Result : Files.Interaction.Interaction_Result;
      begin
         --  Ctrl + Plus / Ctrl + Minus / Ctrl + 0 keyboard zoom flows through
         --  this seam too (Files.Interaction.Handle_Key zooms the icons
         --  through Files.Controller.Set_Icon_Zoom); the next frame lays the
         --  view out at the new size.
         --  Genuine live key dispatch flows through the testable seam: it runs
         --  the focus-aware controller and re-routes settings-path commands
         --  through Execute_Command. Clear_Pending_Text asks the caller to drop
         --  this keystroke's own character event.
         Files.Interaction.Handle_Key
           (Model             => Runtime.Model,
            Settings          => Runtime.Settings,
            Settings_Path     => To_String (Runtime.Settings_Path),
            Key               => Key,
            Modifiers         => Modifiers,
            Result            => Result,
            Tree_Page_Rows    => Tree_Page_Rows,
            Repeated          => Repeated);
         Consumed := Result.Clear_Pending_Text;
         if Files.Controller."=" (Result.Status, Files.Controller.Controller_Needs_Clipboard_Text) then
            Paste_System_Text (Runtime);
         end if;
      end;
   end Fire_Key;
