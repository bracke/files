with Files.Types;

--  The value types of printing a preview: what is printed and how, what
--  came of it, and what the print dialog shows. Files.Printing prints; the
--  model, the drawing and the input only pass these on.
package Files.Print_Types is

   --  How a file is printed.
   --  @enum Not_Printable Nothing of it can be.
   --  @enum Text_Print Its lines, coloured as the source its name says it is.
   --  @enum Image_Print Fitted to one page.
   --  @enum Document_Print Its own pages.
   type Print_Kind is (Not_Printable, Text_Print, Image_Print, Document_Print);

   --  The most pages a text may take: a longer one is refused, never cut.
   Most_Text_Pages : constant := 1_000;

   --  The most copies a job may ask for.
   Most_Copies : constant := 99;

   --  What became of a count or a job.
   --  @enum Print_Accepted Counted, or taken by the printing system.
   --  @enum Print_Unreadable The file cannot be read as what it is.
   --  @enum Print_Too_Long A text of more than Most_Text_Pages.
   --  @enum Print_Refused The printing system did not take the job.
   type Print_Outcome is (Print_Accepted, Print_Unreadable, Print_Too_Long, Print_Refused);

   --  The printers to choose from.
   --  @field Names Their names, as the system lists them.
   --  @field Default Which one is chosen at first; 0 when there is none.
   type Printer_List is record
      Names   : Files.Types.String_Vectors.Vector;
      Default : Natural := 0;
   end record;

   --  @field Outcome Print_Accepted, or why it cannot be printed.
   --  @field Pages How many pages it takes; 0 unless accepted.
   type Page_Count is record
      Outcome : Print_Outcome := Print_Unreadable;
      Pages   : Natural := 0;
   end record;

   --  @field Path The file.
   --  @field Printer The printer's name.
   --  @field Kind How it is printed.
   --  @field Copies How many.
   --  @field Two_Sided On both sides, turned over the long edge.
   type Print_Job is record
      Path      : Files.Types.UString;
      Printer   : Files.Types.UString;
      Kind      : Print_Kind := Not_Printable;
      Copies    : Positive range 1 .. Most_Copies := 1;
      Two_Sided : Boolean := False;
   end record;

   --  The print dialog's rows, top to bottom.
   type Print_Row is (Printer_Row, Copies_Row, Sides_Row);

   --  What the dialog shows.
   --  @field Open Whether it is shown.
   --  @field Ready The printers are listed and the pages counted.
   --  @field Can_Print A printer is there and the pages can be printed.
   --  @field Pages The pages, or why there are none.
   --  @field Job What is asked for so far.
   --  @field Row The row the keyboard is in.
   type Print_Dialog is record
      Open      : Boolean := False;
      Ready     : Boolean := False;
      Can_Print : Boolean := False;
      Pages     : Page_Count;
      Job       : Print_Job;
      Row       : Print_Row := Printer_Row;
   end record;

   --  What a click in the dialog hits, or none of its controls: a row's
   --  button back and forward, and the two at its foot.
   type Print_Button_Kind is
     (No_Print_Button,
      Printer_Back,
      Printer_Forward,
      Copies_Back,
      Copies_Forward,
      Sides_Back,
      Sides_Forward,
      Print_Now,
      Print_Cancel);

   --  A row's button.
   --
   --  @param Row The row.
   --  @param Forward The one forward, else the one back.
   --  @return The button.
   function Step_Button (Row : Print_Row; Forward : Boolean) return Print_Button_Kind is
     (case Row is
         when Printer_Row => (if Forward then Printer_Forward else Printer_Back),
         when Copies_Row  => (if Forward then Copies_Forward else Copies_Back),
         when Sides_Row   => (if Forward then Sides_Forward else Sides_Back));

end Files.Print_Types;
