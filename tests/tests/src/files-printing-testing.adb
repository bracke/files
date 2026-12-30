package body Files.Printing.Testing is

   function Write_PDF (Job : Print_Job; Width, Height, Dots : Positive; To : String) return Print_Outcome is
   begin
      return Outcome : Print_Outcome do
         Write_PDF (Job, (Width, Height, Dots, Margin => Dots * 3 / 5), To, Outcome);
      end return;
   end Write_PDF;

   function Arguments_Of (Job : Print_Job; File : String) return Files.Types.String_Vectors.Vector is
     (Files.Printing.Arguments_Of (Job, File));

   function Printers_In (Listed : String; Default_Line : String) return Printer_List is
     (Files.Printing.Printers_In (Listed, Default_Line));

   function Handed_Over (Job : Print_Job) return Print_Job is (Job_Of (Request_Of (Job)));

   function Status_Of
     (Program   : String;
      Arguments : Files.Types.String_Vectors.Vector;
      Output    : out Ada.Strings.Unbounded.Unbounded_String) return Integer is
     (Files.Printing.Status_Of (Program, Arguments, Patience => 30.0, Output => Output));

   function Print_Here (Job : Print_Job) return Print_Outcome is (Files.Printing.Print_Here (Job));

end Files.Printing.Testing;
