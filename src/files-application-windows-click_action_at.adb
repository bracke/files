with Files.Input_Actions;
separate (Files.Application.Windows)
   function Click_Action_At
     (Runtime   : in out Runtime_Window;
      At_Point  : Hit_Position;
      Modifiers : Guikit.Input.Modifier_Set)
      return Files.Input_Actions.Input_Action
   is
   begin
      if not At_Point.Inside then
         return (Kind => Files.Input_Actions.No_Input_Action);
      end if;

      declare
         Action : Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Click
             (Snapshot    => Runtime.View.Snapshots (At_Point.Slot),
              Frame       => Runtime.Cached_Frame,
              X           => At_Point.X,
              Y           => At_Point.Y,
              Width       => At_Point.Width,
              Height      => At_Point.Height,
              Modifiers   => Modifiers,
              Line_Height => At_Point.Line_Height);
      begin
         if Action.Kind = Files.Input_Actions.Item_Click_Input_Action then
            Action.Item_Index := Current_Item_Index (Runtime, At_Point.Slot, Action.Item_Index);
            if Action.Item_Index = 0 then
               return (Kind => Files.Input_Actions.No_Input_Action);
            end if;
         end if;
         return Action;
      end;
   end Click_Action_At;
