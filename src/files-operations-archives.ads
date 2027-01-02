with Files.Model;
with Files.Settings;
with Files.Types;

--  Compressing the selection into an archive and extracting archives.
package Files.Operations.Archives is

   --  Archive container format produced by Compress_Selected.
   type Archive_Format is
     (Zip_Archive, Seven_Zip_Archive, Tar_Zstandard_Archive, Tar_Gzip_Archive, Tar_Xz_Archive, Plain_Tar_Archive);

   --  The formats that are a tar, compressed or not.
   subtype Tar_Format is Archive_Format range Tar_Zstandard_Archive .. Plain_Tar_Archive;

   --  The formats a new archive is made in.
   subtype New_Archive_Format is Archive_Format range Zip_Archive .. Tar_Xz_Archive;

   --  Whether files can be added to the archive called Name
   --  (Add_Selected): a ZIP, a 7z or a tar this unit writes, by its ending.
   --
   --  @param Name A leaf name.
   --  @return True for such a name.
   function Can_Be_Added_To (Name : String) return Boolean;

   --  Compress the selected items into a single archive in the current
   --  directory, then reload so the new archive appears and is selected.
   --  Directories are recursed; files are stored with directory-relative entry
   --  names. The archive is named after the first selected item with the
   --  format's extension (.zip, .7z, .tar.zst and so on), made unique if it already exists.
   --
   --  @param Model Window model providing the selection and current directory.
   --  @param Settings Settings model used for the post-compress reload.
   --  @param Format Archive container format to produce.
   --  @param Password What a ZIP's files, or all of a 7z archive with the names in it, are encrypted with
   --    (AES-256); "" for none.
   --  @return Structured operation result.
   function Compress_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Archive_Format;
      Password : String := "")
      return Operation_Result
     with Pre => Password = "" or else Format in Zip_Archive | Seven_Zip_Archive;

   --  Add the selected items to an archive that is there, then reload with
   --  it selected. What the archive holds stays as it is: an item whose name
   --  it has already is stored as "name 2". The archive is written anew
   --  beside itself and then put in its place, which Undo reverses.
   --
   --  @param Model Window model providing the selection.
   --  @param Settings Settings model used for the reload.
   --  @param Archive The archive's full path, whose name Can_Be_Added_To.
   --  @return Structured operation result.
   function Add_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Archive  : String)
      return Operation_Result;

   --  Extract each selected archive (Files.File_Types.Is_Extractable_Archive) into a
   --  new directory in the current directory named after the archive's base name, made unique if it
   --  already exists, then reload so the first created directory is selected.
   --
   --  @param Model Window model providing the selection and current directory.
   --  @param Settings Settings model used for the post-extract reload.
   --  @param Password What opens those that are protected; "" for none given.
   --  @param Entry_Name The one file or folder to extract of a single archive, as
   --    a path in it (a folder's with / at its end): it is made beside the
   --    archive under its own name, without the folders it lies in. "" for all.
   --  @return Structured operation result.
   function Extract_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Password : String := "";
      Entry_Name : String := "")
      return Operation_Result;

   --  The errors Extract_Selected ends with at a protected archive, which its
   --  result names as the path: none was given, or not the right one.
   Password_Needed_Key : constant String := "error.extract.encrypted";
   Password_Wrong_Key  : constant String := "error.extract.password";

private

   --  Compress_Selected, and Add_Selected into the archive Into ("" for a new one).
   --
   --  @param Model Window model providing the selection and current directory.
   --  @param Settings Settings model used for the reload.
   --  @param Format The archive's format.
   --  @param Password What a new ZIP or 7z archive is encrypted with, or "".
   --  @param Into The archive to add to, or "".
   --  @return Structured operation result.
   function Pack_Selected
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Format   : Archive_Format;
      Password : String;
      Into     : String)
      return Operation_Result;

   --  Entry names already taken in an archive being written or extracted.
   package Archive_Name_Sets renames Files.Types.String_Sets;

   --  Where the work on an archive asks whether its job is cancelled:
   --  while it is extracted, or written as a Zstandard archive, or once it is written
   --  or extracted whole, before it is published.
   type Archive_Point is (Working, Publishing);

   --  What a test calls with an archive at a point its work may stop.
   type Archive_Hook is access procedure (Archive : String; Point : Archive_Point);

   --  Set only by the test suite (Files.Operations.Archives.Testing), in a
   --  helper it started: called with the archive at each point its work
   --  asks whether the job is cancelled, so a test can hold the work there
   --  and cancel it, on every host. The application never sets it.
   During_Archive_Work : Archive_Hook := null
     with Atomic;

   --  Whether the job the work on Archive runs in is cancelled
   --  (Files.Jobs.Context.Cancelled), asked at Point once
   --  During_Archive_Work, if set, has been called.
   --
   --  @param Archive The archive being extracted or written.
   --  @param Point Where the work asks.
   --  @return Whether the job is cancelled.
   function Archive_Work_Cancelled (Archive : String; Point : Archive_Point) return Boolean;

end Files.Operations.Archives;
