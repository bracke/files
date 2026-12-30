with Files.Print_Types;
private with Files.Types;
private with Ada.Strings.Unbounded;
private with Ada.Streams;

--  A file's contents on paper: the printers there are, how many pages a file
--  takes, and printing it. The file is read whole from disk, never from its
--  preview. A PDF goes to the printing system as it is; a text and an image
--  are drawn as pages here, and handed over as a PDF of those (Linux and
--  macOS, through lp) or as pictures (Windows, which is given a PDF's pages
--  as pictures too). Everything here reads or waits: call it off the
--  window's thread.
package Files.Printing is

   use Files.Print_Types;

   --  Ask the system for its printers.
   --
   --  @return Them; none when it has none or cannot say.
   function Find_Printers return Printer_List;

   --  How many pages a file takes, read whole.
   --
   --  @param Path The file.
   --  @param Kind How it is printed.
   --  @return The count.
   function Count_Pages (Path : String; Kind : Print_Kind) return Page_Count;

   --  Print a file, and return once the system has taken the job. Another
   --  process of this program does it: the text renderer serves one task at
   --  a time, the window's here, and the job goes on when files is closed.
   --
   --  @param Job What to print, and how.
   --  @return What became of it.
   function Print (Job : Print_Job) return Print_Outcome;

   --  Print what this process was started for by Print, if it was, and leave
   --  the outcome as its exit status.
   --
   --  @return Whether it was.
   function Run_If_Requested return Boolean;

private
   --  A page being drawn, in pixels: its size, how many of them are an inch,
   --  and the margin kept free along each side.
   type Page_Shape is record
      Width  : Positive := 1;
      Height : Positive := 1;
      Dots   : Positive := 300;
      Margin : Natural := 0;
   end record;

   --  A sheet of paper at 300 dots an inch: Letter where that is the paper
   --  of the locale's region, A4 elsewhere.
   function Paper_Shape (Locale : String) return Page_Shape;

   --  Red, green and blue bytes, row by row from the top.
   type Byte_Access is access Ada.Streams.Stream_Element_Array;

   --  Draw a file's pages in turn, each handed to Emit as Shape's Width by
   --  Height pixels, and None drawn unless the whole file can be: a text is
   --  laid out to its end first. Emit returns False to stop
   --  (Print_Refused).
   procedure Draw_Pages
     (Job     : Print_Job;
      Shape   : Page_Shape;
      Emit    : not null access function (Pixels : Ada.Streams.Stream_Element_Array) return Boolean;
      Outcome : out Print_Outcome);

   --  Write a file's pages as a PDF, a picture a page.
   procedure Write_PDF (Job : Print_Job; Shape : Page_Shape; To : String; Outcome : out Print_Outcome);

   --  What the pages' head and the job are called: the file's name.
   function Title_Of (Job : Print_Job) return String;

   --  Print a file in this process.
   function Print_Here (Job : Print_Job) return Print_Outcome;

   --  The arguments that have another process of this program print a job,
   --  and the job such arguments ask for: Not_Printable when they ask for none.
   function Request_Of (Job : Print_Job) return Files.Types.String_Vectors.Vector;
   function Job_Of (Arguments : Files.Types.String_Vectors.Vector) return Print_Job;

   --  lp's arguments for a job printing File.
   function Arguments_Of (Job : Print_Job; File : String) return Files.Types.String_Vectors.Vector;

   --  Run a program and wait for its end, no longer than Patience: Output is
   --  what it said, the answer its exit status, or -1 unless it ended by
   --  itself.
   function Status_Of
     (Program   : String;
      Arguments : Files.Types.String_Vectors.Vector;
      Patience  : Duration;
      Output    : out Ada.Strings.Unbounded.Unbounded_String) return Integer;

   --  The printers lpstat -e lists, a name a line, and the one that
   --  lpstat -d says is the default.
   function Printers_In (Listed : String; Default_Line : String) return Printer_List;

end Files.Printing;
