with Files.Images.Turning;
with Files.Media_Facts;
with Files.Model;
with Files.Prompts;
with Files.Settings;

--  Making and changing items in place: new files and folders, duplicates,
--  links, renames, and thumbnails.
package Files.Operations.Editing is

   --  Duplicate each selected item into a uniquely named copy in the current
   --  directory, then reload so the first created copy appears and is selected.
   --  Files and directories are both copied recursively. The copy name keeps the
   --  original extension and inserts a " (copy)" marker before it (for example
   --  report.txt becomes report (copy).txt), made unique with an incrementing
   --  counter when a candidate name already exists.
   --
   --  @param Model Window model providing the selection and current directory.
   --  @param Settings Settings model used for the post-duplicate reload.
   --  @return Structured operation result.
   function Duplicate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  Create a symbolic link to each selected item in the current directory,
   --  then reload so the first created link appears and is selected. Each link
   --  is named after its source with a " (link)" marker inserted before the
   --  extension (for example report.txt becomes report (link).txt), made unique
   --  with an incrementing counter when a candidate name already exists. The
   --  created links are recorded for undo (undo deletes them).
   --
   --  @param Model Window model providing the selection and current directory.
   --  @param Settings Settings model used for the post-create reload.
   --  @return Structured operation result.
   function Create_Symlink_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  Create a hard link to each selected regular file in the current
   --  directory, then reload so the first created link appears and is selected.
   --  Naming, uniquification, and undo recording match Create_Symlink_Selected.
   --  Directories cannot be hard-linked and are reported as a failure.
   --
   --  @param Model Window model providing the selection and current directory.
   --  @param Settings Settings model used for the post-create reload.
   --  @return Structured operation result.
   function Create_Hardlink_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  Commit the active create-file temporary item to the filesystem.
   --
   --  @param Model Window model to update after filesystem mutation.
   --  @param Settings Settings model used for directory reload classification.
   --  @return Structured operation result.
   function Commit_Create_File
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  Begin creating a file (or, Folder, a folder) in the current directory,
   --  named with the next free untitled name.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings whose type and icon maps classify the new row.
   --  @param Folder True for a folder, False for a file.
   procedure Begin_Create_Item
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Folder   : Boolean);

   --  Copy the selected template into the current directory under its own
   --  name, or the next free one, and select it. Undo removes it.
   --
   --  @param Model Window model whose selection is the template, wherever it
   --    lies (an operation helper's model is given it).
   --  @param Settings Settings model used for directory reload classification.
   --  @return Structured operation result.
   function Create_From_Template
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  Turn the selected pictures that can be turned without losing anything
   --  (Files.Images.Turning), keeping the selection. One that fails does not
   --  stop the rest; items that are no such picture are passed over. One
   --  Undo turns them all back.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reload classification.
   --  @param Turns Quarter turns clockwise.
   --  @return Structured operation result.
   function Rotate_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Turns    : Files.Images.Turning.Quarter_Turns)
      return Operation_Result;

   --  The format a picture's copy gets.
   --  @enum Same_Format A JPEG's own, and PNG for any other.
   --  @enum To_PNG PNG.
   --  @enum To_JPEG JPEG.
   --  @enum No_Details A JPEG's or PNG's own, the picture as it is and without what
   --    it says about itself; neither Size nor Crop applies.
   type Picture_Target is (Same_Format, To_PNG, To_JPEG, No_Details);

   --  Make a copy of each selected picture beside it, resized, cut or in another
   --  format; the pictures stay as they are. One that fails does not stop
   --  the rest; what is no picture, or has the format wanted already, is
   --  passed over. One Undo removes the copies.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reload classification.
   --  @param Size How large the copies are to be; No_Size for as they are.
   --  @param Format Their format.
   --  @param Crop The part of each that is copied; No_Crop for all of it.
   --  @return Structured operation result.
   function Copy_Pictures
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Size     : Files.Prompts.Picture_Size;
      Format   : Picture_Target;
      Crop     : Files.Prompts.Crop_Area := (others => <>))
      return Operation_Result;

   --  Change one thing the selected music file says of itself. Its sound
   --  stays as it is, and Undo brings the old file back.
   --
   --  @param Model Window model with the file selected.
   --  @param Settings Settings model used for directory reload classification.
   --  @param Field What to change.
   --  @param Value What it is to say; "" takes the field out.
   --  @return Structured operation result.
   function Set_Sound_Detail
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Field    : Files.Media_Facts.Sound_Field;
      Value    : String)
      return Operation_Result;

   --  Make a PDF of pages of the selected one beside it, or several in a new
   --  folder there, which Undo removes; the PDF stays as it is.
   --
   --  @param Model Window model with the PDF selected.
   --  @param Settings Settings model used for directory reload classification.
   --  @param Choice The pages, and what is made of them.
   --  @return Structured operation result.
   function Take_Pages
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Choice   : Files.Prompts.Page_Choice)
      return Operation_Result;

   --  Make one document of the selected PDFs beside the first, in the order
   --  they are shown; they stay as they are. Undo removes it.
   --
   --  @param Model Window model with the selection.
   --  @param Settings Settings model used for directory reload classification.
   --  @return Structured operation result.
   function Join_PDFs
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  Commit active single-item rename mode to the filesystem.
   --
   --  @param Model Window model to update after filesystem mutation.
   --  @param Settings Settings model used for directory reload classification.
   --  @return Structured operation result.
   function Commit_Rename
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

   --  Generate cached thumbnails for selected regular files.
   --
   --  @param Model Window model to inspect.
   --  @param Settings Settings model used for directory reload classification.
   --  @return Structured operation result with first generated thumbnail path.
   function Generate_Selected_Thumbnails
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Operation_Result;

end Files.Operations.Editing;
