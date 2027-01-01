with Files.Folder_Size;
--  Every listed folder's full size (all it holds), for the status bar's
--  totals mode: the small icons and details views then show each folder's
--  size, measured in the background like a selected folder's
--  (Files.Model.Folder_Sizes) but for the whole listing and in a session of
--  its own, so neither waits for the other.
package Files.Model.Listing_Totals is

   --  The window's listing measurements, driven in place.
   --
   --  @param Model Window whose listing session is driven.
   --  @param Change Called once with the session, in place.
   procedure Update_Scan
     (Model  : in out Window_Model;
      Change : not null access procedure (Scan : in out Files.Folder_Size.Session));

   --  Whether the targets last set still stand: nothing to ask for.
   --
   --  @param Model Model to inspect.
   --  @param Wanted Whether the totals are shown now.
   --  @return True when Retarget would change nothing.
   function Is_Current (Model : Window_Model; Wanted : Boolean) return Boolean;

   --  Set what is measured to the listing as it is now. Not Wanted: every
   --  size is forgotten and measuring stops. Wanted: the sizes of folders no
   --  longer listed are dropped; For_Each_Unmeasured then gives the folders
   --  to measure.
   --
   --  @param Model Model to update.
   --  @param Wanted Whether the totals are shown now.
   procedure Retarget
     (Model  : in out Window_Model;
      Wanted : Boolean);

   --  Visit every listed folder with no size yet, as Retarget last saw the
   --  listing.
   --
   --  @param Model Model to inspect.
   --  @param Visit Called with each such folder.
   --  @param Path The folder's path, given to Visit.
   --  @param Listed When the folder was listed, given to Visit.
   procedure For_Each_Unmeasured
     (Model : Window_Model;
      Visit : not null access procedure
        (Path : Ada.Strings.Unbounded.Unbounded_String; Listed : Ada.Calendar.Time));

   --  Record finished measurements of folders still listed as they were
   --  when measured; one measured before its folder was listed anew is
   --  dropped, and the next Retarget asks for it again.
   --
   --  @param Model Model to update.
   --  @param Measured The finished measurements.
   procedure Note
     (Model    : in out Window_Model;
      Measured : Files.Folder_Size.Measurement_Vectors.Vector);

   --  Record what is counted so far of the folder being measured.
   --
   --  @param Model Model to update.
   --  @param Path The folder being measured.
   --  @param Bytes Its bytes counted so far.
   procedure Note_Progress
     (Model : in out Window_Model;
      Path  : Ada.Strings.Unbounded.Unbounded_String;
      Bytes : Long_Long_Integer);

   --  What is known of one folder's full size.
   type Total is record
      State : Files.Types.Folder_Total_State := Files.Types.Total_Waiting;
      Bytes : Long_Long_Integer := 0;
   end record;

   --  @param Model Model to inspect.
   --  @param Path A listed folder's path.
   --  @return Its full size: known, counted so far, waiting, or unmeasurable.
   function Total_Of
     (Model : Window_Model;
      Path  : Ada.Strings.Unbounded.Unbounded_String)
      return Total;

   --  Show what takes up the space in this folder and those opened from it,
   --  or stop: every folder's full size is measured, every row says what
   --  share of the whole it is, and the largest come first.
   --
   --  @param Model Model to update.
   --  @param Shown Whether it is shown.
   procedure Show_Space (Model : in out Window_Model; Shown : Boolean);

   --  @param Model Model to inspect.
   --  @return Whether what takes up the space is shown.
   function Space_Is_Shown (Model : Window_Model) return Boolean;

   --  A number that moves with every change to the sizes, so rows showing
   --  them can be kept until it does.
   --
   --  @param Model Model to inspect.
   --  @return The listing totals' revision.
   function Revision (Model : Window_Model) return Natural;

end Files.Model.Listing_Totals;
