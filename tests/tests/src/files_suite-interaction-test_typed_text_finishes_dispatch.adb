with Files.Controller;
with Files.Model.Info_Pane;
with Files.Model.Jobs;
with Files.Model.Recent;
with Files.Settings.Path_References;
with Files_Suite.Listings;
with Files_Suite.Operations_Support;
with Files_Suite.Support.Disk;
separate (Files_Suite.Interaction)
   --  Text typed into the window (Interaction.Append_Text, the window's
   --  type-ahead) moves the grid's selection to the item it names, and ends
   --  as every dispatch does (Controller.Finish_Dispatch): what the window
   --  queued to remember (an opened item) is written, and the selected
   --  item's details come in. In a window (background transfers on, as the
   --  GUI runs) the details are left to the window's poll, which reads them
   --  off the UI thread; a model without a window reads them in the
   --  dispatch itself. A pause in typing (Controller.Expire_Type_Ahead)
   --  ends the prefix, so the next letter starts a fresh one.
   procedure Test_Typed_Text_Finishes_Dispatch (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Folder : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "typed");
      Opened : constant String := Files_Suite.Support.Disk.Join (Folder, "opened-before.txt");

      function Recent_Has (Settings : Files.Settings.Settings_Model; Path : String) return Boolean is
      begin
         for Item of Files.Settings.Path_References.Recent_Paths (Settings) loop
            if Ada.Strings.Unbounded.To_String (Item) = Path then
               return True;
            end if;
         end loop;
         return False;
      end Recent_Has;

      function Selected_Name (Model : Files.Model.Window_Model) return String is
        (if Files.Model.Selection.Selected_Count (Model) = 1
         then Ada.Directories.Simple_Name
                (Ada.Strings.Unbounded.To_String (Files.Model.Selection.Selected_Item (Model).Full_Path))
         else "");

      procedure Run (In_Window : Boolean) is
         Leg      : constant String := (if In_Window then "in a window: " else "without a window: ");
         Path     : constant String :=
           Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "typed.conf");
         Model    : Files.Model.Window_Model;
         Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Result   : Files.Interaction.Interaction_Result;
      begin
         Files.Model.Initialize
           (Model, Folder, Files_Suite.Listings.Load_Directory (Folder, Settings).Items, Folder);
         Files.Model.Jobs.Set_Background_Transfers (Model, In_Window);
         Files.Model.Info_Pane.Toggle_Info_Pane (Model);
         Assert (Files.Model.Selection.Selected_Count (Model) = 0, Leg & "nothing is selected yet");
         --  An open the window queued and has not written yet.
         Files.Model.Recent.Note_Recent_Open (Model, Opened);

         Files.Interaction.Append_Text (Model, Settings, Path, "br", Result);
         Assert (Files.Model.Selection.Selected_Count (Model) = 1
                 and then Ada.Directories.Simple_Name
                            (Ada.Strings.Unbounded.To_String (Files.Model.Selection.Selected_Item (Model).Full_Path))
                          = "bravo.txt",
                 Leg & "typing in the grid selects the item it names");
         Assert (Recent_Has (Settings, Opened), Leg & "the dispatch writes the queued open into the settings");
         Assert (Ada.Directories.Exists (Path), Leg & "and saves them");
         Assert (Files.Model.Recent.Take_Recent_Opens (Model).Is_Empty, Leg & "nothing is left queued");
         if In_Window then
            Assert (Files.Model.Info_Pane.Selected_Item_Needs_Extra (Model),
                    Leg & "the dispatch leaves the details to the window's poll, off the UI thread");
            Files_Suite.Operations_Support.Await_Item_Details (Model);
         else
            Assert (not Files.Model.Info_Pane.Selected_Item_Needs_Extra (Model),
                    Leg & "the dispatch reads the selected item's details itself");
         end if;

         --  Typed on at once, the letter extends the prefix ("bra"); after
         --  a pause (the window's poll, Controller.Expire_Type_Ahead) it
         --  starts a fresh one.
         Files.Interaction.Append_Text (Model, Settings, Path, "a", Result);
         Assert (Selected_Name (Model) = "bravo.txt", Leg & "a letter typed on at once extends the prefix");
         Files.Controller.Expire_Type_Ahead (Model);
         Assert (Files.Model.Selection.Type_Ahead_Buffer (Model) = "", Leg & "a pause ends the prefix");
         Files.Interaction.Append_Text (Model, Settings, Path, "a", Result);
         Assert (Selected_Name (Model) = "alpha.txt", Leg & "and the next letter starts a fresh one");
         Ada.Directories.Delete_File (Path);
      end Run;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Folder);
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Folder, "alpha.txt"), "a");
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Folder, "bravo.txt"), "b");
      Files_Suite.Support.Disk.Write_File (Opened, "o");
      Run (In_Window => True);
      Run (In_Window => False);
      Files_Suite.Support.Disk.Reset_Root;
   end Test_Typed_Text_Finishes_Dispatch;
