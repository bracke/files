with Files.File_System_Types;
with Files.Model.Support;

package body Files.Model.Printing is

   use Ada.Strings.Unbounded;
   use type Files.File_System_Types.Held_Text;
   use Files.Model.Support;
   use Files.Print_Types;

   --  How the preview's file is printed.
   function Kind_Of (Content : Files.Quick_Look.Quick_Look_Content) return Print_Kind is
     (if Content.Document then Document_Print
      else (case Content.Kind is
               when Files.Quick_Look.Text_Content  =>
                 (if Content.Holds = Files.File_System_Types.No_Text then Text_Print else Not_Printable),
               when Files.Quick_Look.Image_Content =>
                 (if Content.Embedded then Not_Printable else Image_Print),
               when Files.Quick_Look.Info_Content  => Not_Printable));

   function Can_Print (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open
      and then Model.Printing.Job.Kind = Not_Printable
      and then Kind_Of (Model.Quick_Look.Content) /= Not_Printable);

   procedure Open (Model : in out Window_Model) is
   begin
      if not Can_Print (Model) then
         return;
      end if;
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      Model.Printing.Printers := (others => <>);
      Model.Printing.Shown :=
        (Open   => True,
         Job    => (Path   => Model.Quick_Look.Content.Image_Path,
                    Kind   => Kind_Of (Model.Quick_Look.Content),
                    others => <>),
         others => <>);
   end Open;

   function Dialog (Model : Window_Model) return Print_Dialog is
     (if Print_Dialog_Is_Open (Model) then Model.Printing.Shown else (others => <>));

   --  Choose the printer Step places on, round at the ends.
   procedure Step_Printer (Model : in out Window_Model; Step : Integer) is
      Printers : Printer_List renames Model.Printing.Printers;
      Count    : constant Natural := Natural (Printers.Names.Length);
   begin
      if Count > 0 then
         Printers.Default := (Printers.Default - 1 + Step) mod Count + 1;
         Model.Printing.Shown.Job.Printer := Printers.Names (Printers.Default);
      end if;
   end Step_Printer;

   procedure Press (Model : in out Window_Model; Button : Print_Button_Kind) is
      Shown : Print_Dialog renames Model.Printing.Shown;
   begin
      if not Shown.Open or else Button = No_Print_Button then
         return;
      end if;
      Touch_Header (Model);
      case Button is
         when No_Print_Button =>
            null;
         when Printer_Back | Printer_Forward =>
            Shown.Row := Printer_Row;
            Step_Printer (Model, (if Button = Printer_Back then -1 else 1));
         when Copies_Back | Copies_Forward =>
            Shown.Row := Copies_Row;
            Shown.Job.Copies :=
              Integer'Max (1, Integer'Min (Most_Copies, Shown.Job.Copies + (if Button = Copies_Back then -1 else 1)));
         when Sides_Back | Sides_Forward =>
            Shown.Row := Sides_Row;
            Shown.Job.Two_Sided := not Shown.Job.Two_Sided;
         when Print_Now =>
            if Shown.Can_Print then
               Model.Printing.Job := Shown.Job;
               Model.Printing.Last := Shown.Job;
               Close_Print_Dialog (Model);
            end if;
         when Print_Cancel =>
            Close_Print_Dialog (Model);
      end case;
   end Press;

   procedure Move_Row (Model : in out Window_Model; Down : Boolean) is
      Row : Print_Row renames Model.Printing.Shown.Row;
   begin
      Touch_Header (Model);
      Row :=
        (if Down then (if Row = Print_Row'Last then Print_Row'First else Print_Row'Succ (Row))
         else (if Row = Print_Row'First then Print_Row'Last else Print_Row'Pred (Row)));
   end Move_Row;

   function Question (Model : Window_Model) return Print_Job is
     (if Print_Dialog_Is_Open (Model) and then not Model.Printing.Shown.Ready then Model.Printing.Shown.Job
      else (others => <>));

   procedure Set_Answer
     (Model    : in out Window_Model;
      Path     : String;
      Printers : Printer_List;
      Pages    : Page_Count)
   is
      Shown : Print_Dialog renames Model.Printing.Shown;
   begin
      if not Shown.Open or else Shown.Ready or else Shown.Job.Path /= Path then
         return;
      end if;
      Touch_Header (Model);
      Model.Printing.Printers := Printers;
      Shown.Ready := True;
      Shown.Pages := Pages;
      Shown.Can_Print := Printers.Default > 0 and then Pages.Outcome = Print_Accepted;
      Step_Printer (Model, 0);
   end Set_Answer;

   function Job (Model : Window_Model) return Print_Job is (Model.Printing.Job);

   procedure Set_Outcome (Model : in out Window_Model; Outcome : Print_Outcome) is
   begin
      Touch_Header (Model);
      Model.Printing.Job := (others => <>);
      Model.Printing.Outcome := Outcome;
   end Set_Outcome;

   function Message_Key (Model : Window_Model) return String is
     (if not Model.Quick_Look.Open
        or else Model.Printing.Last.Kind = Not_Printable
        or else Model.Printing.Last.Path /= Model.Quick_Look.Content.Image_Path
      then ""
      elsif Model.Printing.Job.Kind /= Not_Printable then "print.sending"
      else (case Model.Printing.Outcome is
               when Print_Accepted   => "print.sent",
               when Print_Unreadable => "print.unreadable",
               when Print_Too_Long   => "print.too_long",
               when Print_Refused    => "print.refused"));

   function Message_Printer (Model : Window_Model) return String is (To_String (Model.Printing.Last.Printer));

   function Has_Failed (Model : Window_Model) return Boolean is
     (Model.Printing.Job.Kind = Not_Printable and then Model.Printing.Outcome /= Print_Accepted);

end Files.Model.Printing;
