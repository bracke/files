separate (Files.Application.Windows.Smoke.Drive_Settings_Keys)
   procedure Press
     (Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set := None;
      Typed     : String := "";
      Held      : Boolean := False) is
   begin
      Runtime.Handle.Pending_Input.Append
        (Input_Event'
           (Kind         => Key_Press_Event,
            Key          => Key,
            Modifiers    => Modifiers,
            Text         => Null_Unbounded_String,
            Parallel     => False,
            Repeated     => Held,
            Inert_Repeat => Held and then not Files.Application.Window_Policy.Key_Repeats (Key)));
      if Typed /= "" then
         Runtime.Handle.Pending_Input.Append
           (Input_Event'
              (Kind         => Text_Event,
               Key          => Key,
               Modifiers    => Modifiers,
               Text         => To_Unbounded_String (Typed),
               Parallel     => True,
               Repeated     => False,
               Inert_Repeat => False));
      end if;
      Handle_Keyboard (Runtime);
      Render_Window (Runtime);
   end Press;
