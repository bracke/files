with Files.UI_Types;

--  Handing selected files to the desktop: a picture to be its background,
--  files to its e-mail program or its Bluetooth window. The model holds what
--  was asked; the window's poll has it done off the user interface's thread
--  (Files.Application.Handover_Runner), as such a program may keep its caller
--  waiting, and says what became of it.
package Files.Model.Handover is

   --  Say what this host can take (Hostkit.Desktop_Background, Hostkit.Sharing).
   --
   --  @param Model Model to update.
   --  @param Offers What it can.
   procedure Set_Host_Offers (Model : in out Window_Model; Offers : Files.UI_Types.Handover_Offers);

   --  What of it the selection is fit for: one picture for the background, and
   --  for the map unless it is known to say no place; files alone to be sent.
   --
   --  @param Model Model to inspect.
   --  @return What to offer.
   function Offers (Model : Window_Model) return Files.UI_Types.Handover_Offers;

   --  Ask for the selected files to be handed over. One asked for before and
   --  not yet done is no longer waited for.
   --
   --  @param Model Model to update.
   --  @param What What to do with them.
   procedure Ask (Model : in out Window_Model; What : Files.UI_Types.Handover_Kind)
     with Pre => Files.UI_Types.Is_Offered (Offers (Model), What);

   --  @param Model Model to inspect.
   --  @return Whether something is asked for.
   function Is_Wanted (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return What is asked for, when something is.
   function Wanted (Model : Window_Model) return Files.UI_Types.Handover_Kind;

   --  @param Model Model to inspect.
   --  @return The files it is asked for.
   function Wanted_Paths (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return What tells this request from the one before.
   function Serial (Model : Window_Model) return Natural;

   --  Install what became of the request: a failure is said in the error line.
   --
   --  @param Model Model to update.
   --  @param Done Whether the desktop took the files.
   procedure Set_Outcome (Model : in out Window_Model; Done : Boolean);

end Files.Model.Handover;
