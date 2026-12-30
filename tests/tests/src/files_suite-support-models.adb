with Files.Controller;
with Files.Filter_Terms;
with Files.Model.Filtering;
with Files.Model.Jobs;
with Files.Item_Lists;
with Files.Operations.Paste.Testing;
with Files.File_System_Types;
with Files.Operations.Paste;
with Files_Suite.Listings;
with Files.Preference_Types;
with Files.Events;
with Files.Operations;
with Files.Job_Drivers.Foreground;
with Files.Application.Window_Polls;
with Files.File_System;
with Files.Model.Testing;
with Ada.Directories;
with Ada.Strings;
with Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions;

with Files.Paste;
with Files.Model.Selection;

with Files_Suite.Support.Timing;

with Files_Suite.Support.Disk;
with Files.Text_Basics;

package body Files_Suite.Support.Models is
   use Files_Suite.Support.Timing;

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;

   use Files_Suite.Support.Disk;
   function Click_Action
     (Snapshot    : Files.Rendering.View_Snapshot;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Activate    : Boolean := False;
      Modifiers   : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Line_Height : Positive := 20)
      return Files.Input_Actions.Input_Action
   is (Files.Events.Translate_Click
         (Snapshot,
          Files.Rendering.Build_Frame_Commands (Snapshot, Width, Height, Line_Height),
          X, Y, Width, Height, Activate, Modifiers, Line_Height));

   procedure Run_Command
     (Id    : Files.Commands.Command_Id;
      Model : in out Files.Model.Window_Model)
   is
      Result : constant Files.Controller.Controller_Result :=
        Files.Controller.Execute_Non_Settings_Command (Id, Model, Files.Settings.Default_Settings);
      pragma Unreferenced (Result);
   begin
      null;
   end Run_Command;

   function Sample_Items return Files.Items.Item_Vectors.Vector is
      Items : Files.Items.Item_Vectors.Vector;
   begin
      Items.Append (Files.Item_Lists.Make_Item (Root, "Alpha.txt", Files.Types.Regular_File_Item, "text/plain"));
      Items.Append (Files.Item_Lists.Make_Item (Root, "Beta.txt", Files.Types.Regular_File_Item, "text/plain"));
      Items.Append (Files.Item_Lists.Make_Item (Root, "Gamma.md", Files.Types.Regular_File_Item, "text/markdown"));
      return Items;
   end Sample_Items;

   function Sample_Model return Files.Model.Window_Model is
      Model : Files.Model.Window_Model;
   begin
      Files.Model.Initialize
        (Model,
         Directory_Path    => Root,
         Items             => Sample_Items,
         Home_Path         => "/home/test",
         Default_View_Mode => Files.Preference_Types.Small_Icons);
      --  As the window runs every operation: on its helper.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      return Model;
   end Sample_Model;

   procedure Select_Name
     (Model : in out Files.Model.Window_Model;
      Name  : String)
   is
      Selected : constant Boolean := Files.Model.Selection.Select_By_Name (Model, Name);
   begin
      --  A fixture that is not listed shows here, not later and less plainly.
      AUnit.Assertions.Assert (Selected, "the model lists " & Name & " to select");
   end Select_Name;

   function Finish_Paste
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Files.Operation_Results.Operation_Result
   is
      Result : Files.Operation_Results.Operation_Result;
   begin
      for Attempt in Polling loop
         Result := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
         exit when not Files.Model.Jobs.Foreground_Job_Is_Active (Model);
      end loop;
      AUnit.Assertions.Assert
        (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the paste execution finishes");
      return Result;
   end Finish_Paste;

   procedure Drain_Folder_Sizes (Model : in out Files.Model.Window_Model) is
   begin
      for Attempt in Polling loop
         Files.Application.Window_Polls.Poll_Folder_Sizes (Model);
         exit when not Files.Model.Testing.Folder_Scan_Is_Active (Model);
      end loop;
      Assert (not Files.Model.Testing.Folder_Scan_Is_Active (Model), "the background folder-size walks finish");
   end Drain_Folder_Sizes;
   function Describe (Extra : Files.Extra_Info.Info) return String is
      use Files.Extra_Info;
      V : constant String := Ada.Strings.Unbounded.To_String (Extra.Value);
      S : constant String := Ada.Strings.Unbounded.To_String (Extra.Subject);
      N : constant String := Files.Text_Basics.Natural_Text (Extra.Count) & (if Extra.Capped then "+" else "");
   begin
      case Extra.Of_Kind is
         when None              => return "";
         when Directory_Count   => return "directory.count|" & N;
         when Executable_Format => return "executable.format|" & V;
         when Symlink_Target    => return "symlink.target|" & V;
         when Text_Lines        => return S & ".lines_encoding|" & N & "|" & V;
         when Image_Dimensions  =>
            return "image.dimensions|"
              & Files.Text_Basics.Natural_Text (Extra.Width) & "x" & Files.Text_Basics.Natural_Text (Extra.Height);
         when Document_Kind     => return "document.kind|" & V;
         when Pdf_Pages         => return "document.pdf.pages|" & N;
         when Archive_Format    => return "archive.format|" & V;
         when Archive_Entries   => return "archive." & S & ".entries|" & N;
         when Office_Entries    => return "office." & S & ".entries|" & N;
         when Media_Kind        => return "media.kind|" & V;
      end case;
   end Describe;

   procedure Arm_Numbered_Paste
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Src_Dir  : String;
      Dest_Dir : String;
      Count    : Positive)
   is
      Actions : Files.Paste.Resolved_Action_Vectors.Vector;
      Load    : Files.File_System.Directory_Load_Result;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      for N in 1 .. Count loop
         Write_File (Numbered_File (Src_Dir, N), "S" & Files.Text_Basics.Natural_Text (N));
         Actions.Append
           (Files.Paste.Resolved_Action'
              (Source_Path => Ada.Strings.Unbounded.To_Unbounded_String (Numbered_File (Src_Dir, N)),
               Dest_Path   => Ada.Strings.Unbounded.To_Unbounded_String (Numbered_File (Dest_Dir, N)),
               Skip        => False,
               Replaced    => False));
      end loop;

      Load := Files_Suite.Listings.Load_Directory (Dest_Dir, Settings);
      Files.Model.Initialize (Model, Dest_Dir, Load.Items, Root);
      Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
   end Arm_Numbered_Paste;

   function Undo_Items
     (From           : Files.Types.String_Vectors.Vector;
      To             : Files.Types.String_Vectors.Vector := Files.Types.String_Vectors.Empty_Vector;
      Forward        : Files.Types.String_Vectors.Vector := Files.Types.String_Vectors.Empty_Vector;
      Identities     : Files.Types.String_Vectors.Vector := Files.Types.String_Vectors.Empty_Vector;
      Tree_Revisions : Files.Types.String_Vectors.Vector := Files.Types.String_Vectors.Empty_Vector;
      Provenance     : Files.Undo.History.Item_Provenance := Files.Undo.History.Captured)
      return Files.Undo.History.Recorded_Item_Vectors.Vector
   is
      function At_Index (Values : Files.Types.String_Vectors.Vector; Index : Positive) return Unbounded_String is
        (if Index <= Values.Last_Index then Values (Index) else Null_Unbounded_String);
   begin
      return Items : Files.Undo.History.Recorded_Item_Vectors.Vector do
         for Index in From.First_Index .. From.Last_Index loop
            Items.Append
              (Files.Undo.History.Recorded_Item'
                 (Item       =>
                    (From          => From (Index),
                     To            => At_Index (To, Index),
                     Forward       => At_Index (Forward, Index),
                     Identity      => At_Index (Identities, Index),
                     Tree_Revision => At_Index (Tree_Revisions, Index)),
                  Provenance => Provenance));
         end loop;
      end return;
   end Undo_Items;

   function Replaced_Originals
     (Trash : Files.Types.String_Vectors.Vector) return Files.Undo.History.Recorded_Original_Vectors.Vector is
   begin
      return Originals : Files.Undo.History.Recorded_Original_Vectors.Vector do
         for Path of Trash loop
            Originals.Append
              (Files.Undo.History.Recorded_Original'(Original => (Trash => Path, others => <>), others => <>));
         end loop;
      end return;
   end Replaced_Originals;

   function Visible_Index_Of (Model : Files.Model.Window_Model; Name : String) return Natural is
   begin
      for Index in 1 .. Files.Model.Visible_Count (Model) loop
         if To_String (Files.Model.Visible_Item (Model, Index).Name) = Name then
            return Index;
         end if;
      end loop;
      return 0;
   end Visible_Index_Of;

   function Visible_Path_Index_Of (Model : Files.Model.Window_Model; Path : String) return Natural is
   begin
      for Index in 1 .. Files.Model.Visible_Count (Model) loop
         if To_String (Files.Model.Visible_Item (Model, Index).Full_Path) = Path then
            return Index;
         end if;
      end loop;
      return 0;
   end Visible_Path_Index_Of;

   procedure Open_Folder
     (Model    : out Files.Model.Window_Model;
      Folder   : String;
      Settings : Files.Settings.Settings_Model;
      Home     : String := "")
   is
      Load : constant Files.File_System.Directory_Load_Result := Files_Suite.Listings.Load_Directory (Folder, Settings);
   begin
      Files.Model.Initialize (Model, Folder, Load.Items, (if Home = "" then Folder else Home));
      Files.Controller.Open_Window (Model);
   end Open_Folder;

   procedure Set_Search_Scope (Model : in out Files.Model.Window_Model; Scope : Files.UI_Types.Search_Scope) is
      use type Files.UI_Types.Search_Scope;
      Choice : Files.Filter_Terms.Choices := Files.Model.Filtering.Choices_Of (Model);
   begin
      Choice.In_Contents := Scope = Files.UI_Types.Search_Contents;
      Choice.Place :=
        (if Scope = Files.UI_Types.Filter_Here then Files.Filter_Terms.This_Folder else Files.Filter_Terms.Subfolders);
      Files.Model.Filtering.Choose (Model, Choice);
   end Set_Search_Scope;

end Files_Suite.Support.Models;
