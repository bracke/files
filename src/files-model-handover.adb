with Files.File_Types;
with Files.Model.Support;

package body Files.Model.Handover is

   use Files.Model.Support;
   use Ada.Strings.Unbounded;

   procedure Set_Host_Offers (Model : in out Window_Model; Offers : Files.UI_Types.Handover_Offers) is
   begin
      Touch_Header (Model);
      Model.Handover.Host := Offers;
   end Set_Host_Offers;

   function Offers (Model : Window_Model) return Files.UI_Types.Handover_Offers is
      --  An index past the loaded items is the transient create-file row.
      Files_Only : constant Boolean :=
        not Model.Selected_Item_Indexes.Is_Empty
        and then
          (for all Index of Model.Selected_Item_Indexes =>
             Index in Model.Items.First_Index .. Model.Items.Last_Index
             and then Model.Items (Index).Kind in Files.Types.File_Content_Kind);
      Picture    : constant Boolean :=
        Files_Only
        and then Natural (Model.Selected_Item_Indexes.Length) = 1
        and then
          (for all Index of Model.Selected_Item_Indexes =>
             Files.File_Types.Is_Picture (To_String (Model.Items (Index).Filetype)));
      --  Until the picture's details are read it may have one.
      Place_May_Be_Known : constant Boolean :=
        (for all Index of Model.Selected_Item_Indexes =>
           Index in Model.Items.First_Index .. Model.Items.Last_Index
           and then (not Model.Items (Index).Filetype_Extra_Loaded
                     or else Model.Items (Index).Filetype_Extra.Photo.Located));
   begin
      return
        (Background => Model.Handover.Host.Background and then Picture,
         Mail       => Model.Handover.Host.Mail and then Files_Only,
         Bluetooth  => Model.Handover.Host.Bluetooth and then Files_Only,
         Map        => Model.Handover.Host.Map and then Picture and then Place_May_Be_Known);
   end Offers;

   procedure Ask (Model : in out Window_Model; What : Files.UI_Types.Handover_Kind) is
   begin
      Model.Handover.Paths.Clear;
      for Index of Model.Selected_Item_Indexes loop
         Model.Handover.Paths.Append (Model.Items (Index).Full_Path);
      end loop;
      Model.Handover.Is_Wanted := True;
      Model.Handover.Kind := What;
      Model.Handover.Serial := Bumped (Model.Handover.Serial);
   end Ask;

   function Is_Wanted (Model : Window_Model) return Boolean is (Model.Handover.Is_Wanted);

   function Wanted (Model : Window_Model) return Files.UI_Types.Handover_Kind is (Model.Handover.Kind);

   function Wanted_Paths (Model : Window_Model) return Files.Types.String_Vectors.Vector is (Model.Handover.Paths);

   function Serial (Model : Window_Model) return Natural is (Model.Handover.Serial);

   procedure Set_Outcome (Model : in out Window_Model; Done : Boolean) is
   begin
      if not Model.Handover.Is_Wanted then
         return;
      end if;
      Model.Handover.Is_Wanted := False;
      if not Done then
         Set_Error
           (Model,
            (case Model.Handover.Kind is
                when Files.UI_Types.Set_As_Background => "error.background.failed",
                when Files.UI_Types.Send_By_Mail      => "error.send_mail.failed",
                when Files.UI_Types.Send_By_Bluetooth => "error.send_bluetooth.failed",
                when Files.UI_Types.Show_On_Map       => "error.show_on_map.failed"));
      end if;
   end Set_Outcome;

end Files.Model.Handover;
