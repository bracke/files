separate (Check_All)
   procedure Check_Command_And_Overlay_Layers is
      --  The with clauses parsed (a list or a split clause cannot hide one),
      --  and no qualified name either, in the spec, the body and every
      --  subunit; the Status and Execution children are meant to use it.
      procedure Check (Path : String) is
      begin
         Require_Only_Allowed_With_Clauses (Path, "Files.Model", No_Units);
         Require_Not_Contains (Path, "Files.Model.", "Files.Commands must not read the model");
      end Check;

      Checked : Natural := 0;
   begin
      --  Every unit of the family -- the catalog, its subunits and its
      --  children (Context_Menus, Keymap_Settings, Overlay_Buttons, which
      --  Events reads) -- but Status and its subunits, which answer from
      --  the model by design.
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-commands*.ad?", Generated_Directories) loop
         declare
            Name : constant String := Ada.Directories.Simple_Name (To_String (Item));
         begin
            if Name'Length < 22 or else Name (Name'First .. Name'First + 21) /= "files-commands-status." then
               if Name'Length < 22 or else Name (Name'First .. Name'First + 21) /= "files-commands-status-" then
                  Check (To_String (Item));
                  Checked := Checked + 1;
               end if;
            end if;
         end;
      end loop;
      if Checked < 10 then
         Report ("Check_Command_And_Overlay_Layers: checked only" & Checked'Image
                 & " units of Files.Commands; the walk is broken");
      end if;
      --  Files.Overlays.Command_Palette builds the palette's rows in the current
      --  language, and Files.Overlays.Settings_Form the settings panel's fields: the
      --  window layer and the controller list and hand them in, not the model.
      for Pattern of String_List'
        [To_Unbounded_String ("Build_Frame"),
         To_Unbounded_String ("Files.Localization"),
         To_Unbounded_String ("Files.Overlays.Command_Palette"),
         To_Unbounded_String ("Files.Overlays.Settings_Form")]
      loop
         Require_Not_Contains_In_Unit
           (Root & "/src/files-model.adb", To_String (Pattern),
            "the model holds overlay state; Files.Overlays draws and localizes it (" & To_String (Pattern) & ")");
         --  Each concern child's body (and its subunits) as well.
         for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-model-*.adb", Generated_Directories) loop
            Require_Not_Contains
              (To_String (Item), To_String (Pattern),
               "the model holds overlay state; Files.Overlays draws and localizes it (" & To_String (Pattern)
               & ", " & Ada.Directories.Simple_Name (To_String (Item)) & ")");
         end loop;
         --  The specs too: a with clause there reaches every model body,
         --  which could then use the unit by a name this check never sees.
         for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-model*.ads", Generated_Directories) loop
            Require_Not_Contains
              (To_String (Item), To_String (Pattern),
               "the model holds overlay state; Files.Overlays draws and localizes it (" & To_String (Pattern)
               & ", " & Ada.Directories.Simple_Name (To_String (Item)) & ")");
         end loop;
      end loop;
   end Check_Command_And_Overlay_Layers;
