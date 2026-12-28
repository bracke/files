with Files.Print_Types;

--  Printing what Quick Look shows: the dialog, what it waits for from the
--  window's poll (the printers and the page count), the job it asks for and
--  what became of that.
package Files.Model.Printing is

   --  Whether the preview shown can be printed: a text, an image or a
   --  document, while no job of this window's is on its way.
   --
   --  @param Model Model to inspect.
   --  @return Whether it can.
   function Can_Print (Model : Window_Model) return Boolean;

   --  Open the dialog for the file previewed; nothing unless Can_Print.
   --
   --  @param Model Model to update.
   procedure Open (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return What the dialog shows.
   function Dialog (Model : Window_Model) return Files.Print_Types.Print_Dialog;

   --  A button of the dialog pressed: a step changes its row's value,
   --  Print_Now asks for the job and closes the dialog (nothing while the
   --  dialog cannot print), Print_Cancel closes it.
   --
   --  @param Model Model to update.
   --  @param Button The button.
   procedure Press (Model : in out Window_Model; Button : Files.Print_Types.Print_Button_Kind);

   --  Move the keyboard to the row below or above, round at the ends.
   --
   --  @param Model Model to update.
   --  @param Down Down, else up.
   procedure Move_Row (Model : in out Window_Model; Down : Boolean);

   --  The file whose pages, and with them the printers, the open dialog
   --  waits for.
   --
   --  @param Model Model to inspect.
   --  @return Path and Kind of it; Not_Printable when it waits for nothing.
   function Question (Model : Window_Model) return Files.Print_Types.Print_Job;

   --  Take the answer to Question; one for another file is dropped.
   --
   --  @param Model Model to update.
   --  @param Path The file asked about.
   --  @param Printers The printers there are.
   --  @param Pages How many pages the file takes.
   procedure Set_Answer
     (Model    : in out Window_Model;
      Path     : String;
      Printers : Files.Print_Types.Printer_List;
      Pages    : Files.Print_Types.Page_Count);

   --  @param Model Model to inspect.
   --  @return The job on its way; Not_Printable when there is none.
   function Job (Model : Window_Model) return Files.Print_Types.Print_Job;

   --  The job on its way ended.
   --
   --  @param Model Model to update.
   --  @param Outcome What became of it.
   procedure Set_Outcome (Model : in out Window_Model; Outcome : Files.Print_Types.Print_Outcome);

   --  What to say of the last job of the file previewed.
   --
   --  @param Model Model to inspect.
   --  @return A message key whose {printer} is Message_Printer, or "".
   function Message_Key (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return The printer Message_Key's message names.
   function Message_Printer (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return Whether Message_Key says that the job failed.
   function Has_Failed (Model : Window_Model) return Boolean;

end Files.Model.Printing;
