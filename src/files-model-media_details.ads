with Files.Media_Facts;
--  What the listed files say of themselves for the Details list's media
--  columns (Files.Preference_Types.Media_Detail_Column), while one of them is
--  shown: read in the background a batch at a time, in the listing's order.
package Files.Model.Media_Details is

   --  Set what is to be read to the listing as it is now. Not Wanted:
   --  everything read is forgotten. Wanted: what was read of files no longer
   --  listed, or listed anew since they changed, is dropped, and Batch gives
   --  the next files to read. Does nothing while a batch is out or the
   --  listing it finished still stands.
   --
   --  @param Model Model to update.
   --  @param Wanted Whether a media column is shown now.
   procedure Retarget (Model : in out Window_Model; Wanted : Boolean);

   --  @param Model Model to inspect.
   --  @return The files to read now; empty when all are read.
   function Batch (Model : Window_Model) return Files.Media_Facts.Target_Vectors.Vector;

   --  Keep what was read of the batch; files it left out are in the next.
   --
   --  @param Model Model to update.
   --  @param Found What was read; none at all gives up on the batch.
   procedure Note (Model : in out Window_Model; Found : Files.Media_Facts.Answer_Vectors.Vector);

   --  @param Model Model to inspect.
   --  @param Path A listed file's path.
   --  @return What is known of it; nothing while it is not read.
   function Facts_Of
     (Model : Window_Model;
      Path  : Ada.Strings.Unbounded.Unbounded_String)
      return Files.Media_Facts.Facts;

   --  A number that moves with every change to what is known, so rows showing
   --  it can be kept until it does.
   --
   --  @param Model Model to inspect.
   --  @return The media details' revision.
   function Revision (Model : Window_Model) return Natural;

end Files.Model.Media_Details;
