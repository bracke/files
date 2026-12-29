with Files.Quick_Look;
with Files.Rendering.Layouts.Tabs;
with Files.Model.Tabs;
with Files.Timing;
with Files.Input_Actions;
separate (Files.Application.Windows)
   procedure Handle_Mouse
     (Runtime : in out Runtime_Window)
   is
      Geometry : Window_Geometry;

      --  Where an event happened, in frame pixels.
      function Frame_X (Event : Guikit.Input.Mouse_Buttons.Button_Event) return Natural is
        (Files.Application.Window_Policy.Scale_X (Event.X, Geometry.Window_W, Geometry.Frame_W));
      function Frame_Y (Event : Guikit.Input.Mouse_Buttons.Button_Event) return Natural is
        (Files.Application.Window_Policy.Scale_Coordinate (Event.Y, Geometry.Window_H, Geometry.Frame_H));

      --  What of the tab bar an event is on.
      function Bar_Under (Event : Guikit.Input.Mouse_Buttons.Button_Event)
        return Files.Rendering.Layouts.Tabs.Tab_Hit is
        (Gestures.Tab_Bar_Hit (Runtime, Geometry, Frame_X (Event), Frame_Y (Event)));

      --  A right press on a tab: shown, with its menu (Host_Tabs opens it).
      --  Not while an overlay other than a menu owns the pointer.
      function Tab_Right_Press (Event : Guikit.Input.Mouse_Buttons.Button_Event) return Boolean is
         Top   : Files.Model.Input_Overlay;
         Tab   : constant Natural := Bar_Under (Event).Tab;
         use type Files.Model.Input_Overlay;
      begin
         if Tab = 0
           or else (Files.Model.Topmost_Overlay (Runtime.Model, Top)
                    and then Top /= Files.UI_Types.Context_Menu_Overlay)
         then
            return False;
         end if;
         Files.Controller.Ask_For_Tab_Menu (Runtime.Model, Tab, Frame_X (Event), Frame_Y (Event));
         return True;
      end Tab_Right_Press;

      --  The release of a press on a tab: it goes where Gestures.Tab_Drop_At
      --  says, as the bar marked while it was dragged.
      function Tab_Release (Event : Guikit.Input.Mouse_Buttons.Button_Event) return Boolean is
         From : constant Natural := Runtime.Tab_Drag;
      begin
         if From = 0 then
            return False;
         end if;
         Runtime.Tab_Drag := 0;
         Files.Controller.Show_Tab_Drag (Runtime.Model, 0, False);
         if Event.Dragged then
            declare
               Drop : constant Gestures.Tab_Drop := Gestures.Tab_Drop_At (Runtime, From, Event.X, Event.Y, Geometry);
            begin
               if Drop.Target /= 0 then
                  Files.Controller.Ask_For_Tab_Move (Runtime.Model, From, Drop.Target);
               elsif Drop.Window then
                  Runtime.Tab_Off :=
                    (Outside => not Files.Application.Window_Policy.Cursor_Is_Inside_Window
                                  (Event.X, Event.Y, Geometry.Window_W, Geometry.Window_H),
                     X       => Event.X + Panes.Window_X (Runtime),
                     Y       => Event.Y,
                     At_Time => Event.At_Time);
                  Files.Controller.Ask_For_Tab_Window (Runtime.Model, From);
               end if;
            end;
         end if;
         if not Runtime.Handle.Left_Mouse_Down then
            Runtime.Handle.Drag_Moved := False;
         end if;
         return True;
      end Tab_Release;

      --  A right press: the context menu for what lies where it went down.
      --  Files.Events translates it against the snapshot on screen; an item
      --  drawn there is found again in the model as it is now.
      procedure Right_Press (Event : Guikit.Input.Mouse_Buttons.Button_Event) is
         --  A press on or beyond the window's edge names no pixel and must
         --  not close or replace a context menu (Hit_Position_At).
         At_Press : constant Hit_Position :=
           Hit_Position_At (Runtime, Geometry, Event.X, Event.Y);
      begin
         if not At_Press.Inside then
            return;
         end if;
         declare
            Action : Files.Input_Actions.Input_Action :=
              Files.Events.Translate_Right_Click
                (Snapshot    => Runtime.View.Snapshots (At_Press.Slot),
                 X           => At_Press.X,
                 Y           => At_Press.Y,
                 Width       => At_Press.Width,
                 Height      => At_Press.Height,
                 Line_Height => At_Press.Line_Height);
         begin
            if Action.Kind = Files.Input_Actions.Right_Click_Input_Action then
               Action.Target_Item := Current_Item_Index (Runtime, At_Press.Slot, Action.Target_Item);
               Dispatch_Click_Action (Runtime, Action, Event.Modifiers);
            end if;
         end;
      end Right_Press;

      --  A left press: a click where the button went down, with the
      --  modifiers held then. Files.Events translates it, an open context
      --  menu's rows included.
      procedure Left_Press (Event : Guikit.Input.Mouse_Buttons.Button_Event) is
      begin
         declare
            --  When the button went down, not when this pass got to it: a
            --  slow frame between two clicks does not split a double click.
            Now       : constant Ada.Real_Time.Time := Event.At_Time;
            Modifiers : constant Guikit.Input.Modifier_Set := Event.Modifiers;
            --  Hit-test where the button went down, not where the cursor is
            --  (or where a later press was) by the time a slow frame gets to it.
            Action    : constant Files.Input_Actions.Input_Action :=
              Files.Interaction.Overlay_Text_Click
                (Runtime.Model, Current_Click_Action (Runtime, Geometry, Event.X, Event.Y, Modifiers));
            --  A folder's arrow is not the folder: a click there neither
            --  selects, drags nor, clicked twice, opens it.
            Is_Item   : constant Boolean :=
              Action.Kind = Files.Input_Actions.Item_Click_Input_Action
              and then not Action.Folder_Arrow
              and then Action.Item_Index in 1 .. Files.Model.Visible_Count (Runtime.Model);
            Path      : constant String :=
              (if Is_Item
               then To_String (Files.Model.Visible_Item (Runtime.Model, Action.Item_Index).Full_Path)
               else "");
            --  A double click is two clicks on the same file: the same row of
            --  a listing reordered in between, or of the folder the first
            --  click opened, is not.
            Activate  : constant Boolean :=
              Is_Item
              and then Files.Application.Window_Policy.Is_Double_Click
                (Item_Index => Action.Item_Index,
                 Path       => Path,
                 Last_Item  => Runtime.Last_Click_Item,
                 Last_Path  => To_String (Runtime.Last_Click_Path),
                 Now        => Now,
                 Last_Time  => Runtime.Last_Click_Time,
                 Interval   => Double_Click_Interval);
            Kind      : Files.Application.Window_Policy.Press_Outcome;
            In_Field  : constant Boolean :=
              Action.Kind = Files.Input_Actions.Text_Click_Input_Action;
            --  Two clicks in one text field select the word under them.
            Word      : constant Boolean :=
              In_Field
              and then Runtime.Field_Click = Action.Focus_Target
              and then Runtime.Rename_Click_Item = Action.Field_Item
              and then not Files.Timing.Elapsed (Now, Runtime.Rename_Click_Time, Double_Click_Interval);
         begin
            Runtime.Field_Click :=
              (if In_Field and then not Word then Action.Focus_Target else Files.UI_Types.Focus_None);
            Runtime.Rename_Click_Item := (if In_Field then Action.Field_Item else 0);
            Runtime.Rename_Click_Time := Now;
            --  Two on a preview's text select its word, three its line.
            if Action.Kind = Files.Input_Actions.Preview_Text_Input_Action then
               declare
                  X : constant Natural :=
                    Files.Application.Window_Policy.Scale_X (Event.X, Geometry.Window_W, Geometry.Frame_W);
                  Y : constant Natural :=
                    Files.Application.Window_Policy.Scale_Coordinate (Event.Y, Geometry.Window_H, Geometry.Frame_H);
               begin
                  Runtime.Preview_Clicks :=
                    Files.Application.Window_Policy.Click_In_Row
                      (Runtime.Preview_Clicks,
                       Soon => not Files.Timing.Elapsed (Now, Runtime.Preview_Click_Time, Double_Click_Interval),
                       Near => not Files.Application.Window_Policy.Is_Drag
                                 (Long_Float (X - Runtime.Preview_Click_X), Long_Float (Y - Runtime.Preview_Click_Y),
                                  Runtime.Pixel_Ratio));
                  Runtime.Preview_Click_X := X;
                  Runtime.Preview_Click_Y := Y;
                  Runtime.Preview_Click_Time := Now;
               end;
            else
               Runtime.Preview_Clicks := 0;
            end if;
            Runtime.Press_X := Files.Application.Window_Policy.Scale_X (Event.X, Geometry.Window_W, Geometry.Frame_W);
            Runtime.Press_Y :=
              Files.Application.Window_Policy.Scale_Coordinate (Event.Y, Geometry.Window_H, Geometry.Frame_H);
            Runtime.Deferred_Click_Pending := False;
            --  Where a drag starting here would start from.
            Runtime.Drag_Source_Index := (if Is_Item then Action.Item_Index else 0);
            Runtime.Drag_Source_Path := To_Unbounded_String (Path);
            Runtime.Drag_Source_Rows := Files.Model.Rows_Revision (Runtime.Model);
            if Is_Item and then not Activate then
               Runtime.Last_Click_Item := Action.Item_Index;
               Runtime.Last_Click_Path := To_Unbounded_String (Path);
               Runtime.Last_Click_Time := Now;
            else
               --  A double click is spent: a third click starts over.
               Runtime.Last_Click_Item := 0;
               Runtime.Last_Click_Path := Null_Unbounded_String;
            end if;

            Kind := Files.Application.Window_Policy.Press_Kind
              (Is_Item        => Is_Item,
               Double         => Activate,
               Item_Selected  =>
                 Is_Item and then Files.Model.Selection.Is_Selected (Runtime.Model, Positive (Action.Item_Index)),
               Selected_Count => Files.Model.Selection.Selected_Count (Runtime.Model),
               Modifiers      => Modifiers);
            --  With the release's trace, CI follows a click, a double click
            --  and a drag it makes through the X server to what they did.
            Files.Diagnostics.Trace
              ("Files.Application.Windows",
               --  A developer trace: field=value pairs, no prose.
               "press=" & Files.Application.Window_Policy.Press_Outcome'Image (Kind) & ',' & "item="
               & Files.Text_Basics.Natural_Text (if Is_Item then Action.Item_Index else 0));
            case Kind is
               when Files.Application.Window_Policy.Press_Activates =>
                  declare
                     Activated_Action : Files.Input_Actions.Input_Action := Action;
                  begin
                     Activated_Action.Activate := True;
                     Dispatch_Click_Action (Runtime, Activated_Action, Modifiers);
                  end;
               when Files.Application.Window_Policy.Press_Waits =>
                  Runtime.Deferred_Click_Pending := True;
                  Runtime.Deferred_Click := Action;
                  Runtime.Deferred_Click_Path := To_Unbounded_String (Path);
                  Runtime.Deferred_Modifiers := Modifiers;
               when Files.Application.Window_Policy.Press_Acts =>
                  if Word then
                     declare
                        Word_Action : Files.Input_Actions.Input_Action := Action;
                     begin
                        Word_Action.Select_Word := True;
                        Dispatch_Click_Action (Runtime, Word_Action, Modifiers);
                     end;
                  elsif Action.Kind = Files.Input_Actions.Preview_Text_Input_Action then
                     declare
                        Text_Action : Files.Input_Actions.Input_Action := Action;
                     begin
                        --  Never less than the press asks for by itself, as
                        --  one on a line's number does the line.
                        Text_Action.Unit := Files.Quick_Look.Selection_Unit'Max
                          (Action.Unit,
                           (case Runtime.Preview_Clicks is
                               when 2      => Files.Quick_Look.By_Word,
                               when 3      => Files.Quick_Look.By_Line,
                               when others => Files.Quick_Look.By_Character));
                        Dispatch_Click_Action (Runtime, Text_Action, Modifiers);
                     end;
                  else
                     Dispatch_Click_Action (Runtime, Action, Modifiers);
                  end if;
            end case;
         end;
      end Left_Press;

      --  A left release: the end of a drag (a drop) or of a deferred click.
      --  Split, set by Panes_First when a release lands on the other pane.
      Dropped_On_Other : Boolean := False;

      --  Split: a press on the other pane makes it the active one; every
      --  event is then moved into the active pane's own coordinates.
      procedure Panes_First (Event : in out Guikit.Input.Mouse_Buttons.Button_Event) is
      begin
         if not Runtime.Split then
            return;
         end if;
         if Panes.Under_Other (Runtime, Event.X) then
            if Event.Pressed then
               Panes.Switch (Runtime);
               Geometry := Geometry_Of (Runtime);
            else
               Dropped_On_Other := True;
            end if;
         end if;
         Event.X := Event.X - Panes.Window_X (Runtime);
      end Panes_First;

      procedure Left_Release (Event : Guikit.Input.Mouse_Buttons.Button_Event) is
      begin
         Resolve_Drag_Source (Runtime);
         --  The selection dragged onto the other pane goes into its folder.
         if Event.Dragged and then Runtime.Drag_Source_Index /= 0 and then Dropped_On_Other then
            Dropped_On_Other := False;
            Dispatch_Click_Action
              (Runtime,
               (Kind        => Files.Input_Actions.Item_Drop_Input_Action,
                Drop_Target => 0,
                Drop_Path   => To_Unbounded_String (Files.Model.Current_Path (Runtime.Other.Model))),
               Event.Modifiers);
            Runtime.Other.Last_Refresh := Never;
            Runtime.Deferred_Click_Pending := False;
            Runtime.Drag_Source_Index := 0;
            if not Runtime.Handle.Left_Mouse_Down then
               Runtime.Handle.Drag_Moved := False;
            end if;
            return;
         end if;
         Dropped_On_Other := False;
         --  The selection dragged onto another tab goes into that tab's
         --  folder, as onto a folder in the view (Ctrl copies).
         if Event.Dragged and then Runtime.Drag_Source_Index /= 0 then
            declare
               Tab : constant Natural := Bar_Under (Event).Tab;
            begin
               if Tab /= 0 and then Tab /= Files.Model.Active_Tab (Runtime.Model)
                 and then Tab in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index
               then
                  Dispatch_Click_Action
                    (Runtime,
                     (Kind        => Files.Input_Actions.Item_Drop_Input_Action,
                      Drop_Target => 0,
                      Drop_Path   => To_Unbounded_String (Files.Model.Current_Path (Runtime.Tabs (Tab)))),
                     Event.Modifiers);
                  Runtime.Deferred_Click_Pending := False;
                  Runtime.Drag_Source_Index := 0;
                  if not Runtime.Handle.Left_Mouse_Down then
                     Runtime.Handle.Drag_Moved := False;
                  end if;
                  return;
               end if;
            end;
         end if;
         declare
            Modifiers : constant Guikit.Input.Modifier_Set := Event.Modifiers;
            Dragging  : constant Boolean := Event.Dragged and then Runtime.Drag_Source_Index /= 0;
            --  Hit-tested only for a drag that can drop.
            Over      : constant Files.Input_Actions.Input_Action :=
              (if Dragging then Current_Click_Action (Runtime, Geometry, Event.X, Event.Y, Modifiers)
               else (Kind => Files.Input_Actions.No_Input_Action));
            Outcome   : constant Files.Application.Window_Policy.Release_Outcome :=
              Files.Application.Window_Policy.Release_Of
                (Dragged          => Event.Dragged,
                 Source_Index     => Runtime.Drag_Source_Index,
                 Over_Item        => Over.Kind = Files.Input_Actions.Item_Click_Input_Action,
                 Over_Index       =>
                   (if Over.Kind = Files.Input_Actions.Item_Click_Input_Action then Over.Item_Index else 0),
                 Deferred_Pending => Runtime.Deferred_Click_Pending,
                 Deferred_Index   =>
                   (if Runtime.Deferred_Click_Pending
                    then Files.Model.Visible_Index_Of (Runtime.Model, To_String (Runtime.Deferred_Click_Path))
                    else 0));
         begin
            Files.Diagnostics.Trace
              ("Files.Application.Windows",
               "drop-on=" & Files.Text_Basics.Natural_Text (Outcome.Drop_On)
               & ',' & "deferred=" & Files.Text_Basics.Natural_Text (Outcome.Deferred_At));
            if Outcome.Drop_On /= 0 then
               Dispatch_Click_Action
                 (Runtime,
                  (Kind => Files.Input_Actions.Item_Drop_Input_Action, Drop_Target => Outcome.Drop_On, others => <>),
                  Modifiers);
            end if;
            --  A held-back click whose item is gone since the press has
            --  nothing left to act on.
            if Outcome.Deferred_At /= 0 then
               declare
                  Click : Files.Input_Actions.Input_Action := Runtime.Deferred_Click;
               begin
                  Click.Item_Index := Outcome.Deferred_At;
                  Dispatch_Click_Action (Runtime, Click, Runtime.Deferred_Modifiers);
               end;
            end if;
         end;
         Runtime.Deferred_Click_Pending := False;
         Runtime.Drag_Source_Index := 0;
         --  The drag this release ended is over, unless the button is down
         --  again already: a later press reset the flag for its own drag.
         if not Runtime.Handle.Left_Mouse_Down then
            Runtime.Handle.Drag_Moved := False;
         end if;
      end Left_Release;
   begin
      if Runtime.Handle = null
        or else (Runtime.Handle.Pending_Mouse.Is_Empty and then Runtime.Handle.Pending_Middle.Is_Empty)
      then
         return;
      end if;
      --  A click comes after what a held key changed is saved: closing the
      --  pane or picking another field must not overtake it.
      Save_Held_Settings (Runtime, Force => True);

      Geometry := Geometry_Of (Runtime);

      --  A press on the tab bar (Gestures.Press_Tab_Bar), and a middle press
      --  on a tab, which closes it. Not while an overlay owns the pointer.
      --  A tab is shown, opened or closed at the end of the pass
      --  (Host_Tabs), one a pass: what came after such a press waits for the
      --  next, to meet the bar as it then is.
      declare
         use type Files.Rendering.Layouts.Tabs.Tab_Part;
         Bar_Pressed : Boolean := False;

         function Tab_Press (Event : Guikit.Input.Mouse_Buttons.Button_Event; Middle : Boolean) return Boolean is
            Top : Files.Model.Input_Overlay;
            Hit : Files.Rendering.Layouts.Tabs.Tab_Hit;
         begin
            if Files.Model.Topmost_Overlay (Runtime.Model, Top) then
               return False;
            end if;
            Hit := Bar_Under (Event);
            if Middle and then Hit.Tab /= 0 then
               Hit.Part := Files.Rendering.Layouts.Tabs.Tab_Part_Close;
            elsif Middle or else Hit.Part = Files.Rendering.Layouts.Tabs.No_Part then
               return False;
            end if;
            Gestures.Press_Tab_Bar (Runtime, Hit);
            --  A press on a tab (not its close button) may begin a drag.
            if not Middle then
               Runtime.Tab_Drag := (if Hit.Part = Files.Rendering.Layouts.Tabs.Tab_Part_Name then Hit.Tab else 0);
            end if;
            Bar_Pressed := True;
            return True;
         end Tab_Press;

         --  A middle press on a preview's image or page takes hold of it, as
         --  a press with Ctrl does.
         procedure Drag_Preview (Event : Guikit.Input.Mouse_Buttons.Button_Event) is
            use type Files.Input_Actions.Scroll_Target;
            use type Files.UI_Types.Input_Overlay;
            Top    : Files.Model.Input_Overlay;
            Action : Files.Input_Actions.Input_Action;
            Armed  : Boolean;
         begin
            if not Files.Model.Topmost_Overlay (Runtime.Model, Top)
              or else Top /= Files.UI_Types.Quick_Look_Overlay
            then
               return;
            end if;
            Action := Current_Click_Action
              (Runtime, Geometry, Event.X, Event.Y, [Guikit.Input.Control_Key => True, others => False]);
            if Action.Kind = Files.Input_Actions.Scrollbar_Drag_Begin_Input_Action
              and then Action.Scroll_Area = Files.Input_Actions.Scroll_Preview_Image
            then
               Runtime.Press_X :=
                 Files.Application.Window_Policy.Scale_X (Event.X, Geometry.Window_W, Geometry.Frame_W);
               Runtime.Press_Y :=
                 Files.Application.Window_Policy.Scale_Coordinate (Event.Y, Geometry.Window_H, Geometry.Frame_H);
               Gestures.Arm (Runtime, Action, Armed);
               Runtime.Image_Drag_Middle := Armed;
            end if;
         end Drag_Preview;
      begin
         while Runtime.Handle /= null and then not Bar_Pressed and then not Runtime.Handle.Pending_Middle.Is_Empty loop
            declare
               Event : Guikit.Input.Mouse_Buttons.Button_Event := Runtime.Handle.Pending_Middle.First_Element;
               Closing : Boolean;
            begin
               Runtime.Handle.Pending_Middle.Delete_First;
               Panes_First (Event);
               Closing := Tab_Press (Event, Middle => True);
               if not Closing then
                  Drag_Preview (Event);
               end if;
               Files.Diagnostics.Trace ("Files.Application.Windows", "middle-close=" & Closing'Image);
            end;
         end loop;

         --  In arrival order: a right click between two left clicks, or a
         --  release between two presses, is handled where it happened. A left
         --  release still inside its debounce window stays queued, with all
         --  after it, so a bounce press can withdraw it; a later pass, woken
         --  by Mouse_Buttons.Ready_At, takes it.
         while Runtime.Handle /= null and then not Bar_Pressed loop
            declare
               Event : Guikit.Input.Mouse_Buttons.Button_Event;
               Taken : Boolean;
            begin
               Guikit.Input.Mouse_Buttons.Next_Ready (Runtime.Handle.Pending_Mouse, Ada.Real_Time.Clock, Event, Taken);
               exit when not Taken;
               Panes_First (Event);
               case Event.Button is
                  when Guikit.Input.Mouse_Buttons.Right_Mouse_Button =>
                     if not Tab_Right_Press (Event) then
                        Right_Press (Event);
                     end if;
                  when Guikit.Input.Mouse_Buttons.Left_Mouse_Button =>
                     if Event.Pressed and then Tab_Press (Event, Middle => False) then
                        null;
                     elsif not Event.Pressed and then Tab_Release (Event) then
                        null;
                     elsif Event.Pressed then
                        Left_Press (Event);
                     else
                        Left_Release (Event);
                     end if;
               end case;
            end;
         end loop;
      end;
      --  A command a click ran (a menu's Open Containing Folder) may have
      --  selected an item by name: it comes into view.
      Reveal_Pending_Selection (Runtime);
   end Handle_Mouse;
