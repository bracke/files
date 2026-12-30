with Ada.Strings.Unbounded;
with Files.Types;

--  The printing steps the suite looks into: the pages drawn and the job
--  handed to the printing system.
package Files.Printing.Testing is

   --  Write a job's pages as a PDF, on a page of Width by Height at Dots an
   --  inch.
   --
   --  @param Job What to draw.
   --  @param Width The page's width in pixels.
   --  @param Height The page's height in pixels.
   --  @param Dots How many pixels are an inch.
   --  @param To The file written.
   --  @return What became of it.
   function Write_PDF (Job : Print_Job; Width, Height, Dots : Positive; To : String) return Print_Outcome;

   --  @param Job What to print.
   --  @param File The file handed over.
   --  @return lp's arguments.
   function Arguments_Of (Job : Print_Job; File : String) return Files.Types.String_Vectors.Vector;

   --  @param Listed What lpstat -e says.
   --  @param Default_Line What lpstat -d says.
   --  @return The printers in it.
   function Printers_In (Listed : String; Default_Line : String) return Printer_List;

   --  @param Job What to print.
   --  @return The job as the process that prints it reads it.
   function Handed_Over (Job : Print_Job) return Print_Job;

   --  Run a program of the printing system and wait for its end.
   --
   --  @param Program The program.
   --  @param Arguments Its arguments.
   --  @param Output What it said.
   --  @return Its exit status, -1 unless it ended by itself.
   function Status_Of
     (Program   : String;
      Arguments : Files.Types.String_Vectors.Vector;
      Output    : out Ada.Strings.Unbounded.Unbounded_String) return Integer;

   --  Print in this process rather than another.
   --
   --  @param Job What to print.
   --  @return What became of it.
   function Print_Here (Job : Print_Job) return Print_Outcome;

end Files.Printing.Testing;
