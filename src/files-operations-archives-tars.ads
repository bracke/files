with Zlib;

with Files.Types;

--  Tars, as they are or compressed as one stream by gzip, Zstandard, bzip2 or
--  XZ (.tar.gz, .tar.zst, .tar.bz2, .tar.xz and their short forms), and single
--  compressed files (.gz, .zst, .bz2, .xz): listed and extracted without the
--  tar ever lying on the disk, and written but for bzip2.
package Files.Operations.Archives.Tars is

   --  Whether Name is one this unit lists and extracts: a tar, a file
   --  compressed by gzip, Zstandard, bzip2 or XZ, or both (.tar.gz, .txz), in
   --  any case.
   --
   --  @param Name A leaf name.
   --  @return True for such a name.
   function Is_Compressed_Or_Tar (Name : String) return Boolean;

   --  The name of what such a file holds: "report" of "report.tar.zst"
   --  and "report.tzst", "notes.txt" of "notes.txt.zst".
   --
   --  @param Name A leaf name Is_Compressed_Or_Tar accepts.
   --  @return The name without the endings an archive adds.
   function Content_Name (Name : String) return String;

   --  Write Input_Paths as one tar, packed as Format says, at Output_Path, each with
   --  its modification time and whether it may be run. The caller has
   --  checked the names (Files.Operations.Archives.Writing.Write) and
   --  removes what a failed write leaves. Asks whether the job is cancelled
   --  as it goes (Archive_Work_Cancelled).
   --
   --  @param Format How the tar is packed.
   --  @param Input_Paths Source files and directories; a link is refused.
   --  @param Entry_Names Relative names parallel to Input_Paths.
   --  @param Output_Path The new archive; nothing may be there.
   --  @param Status Ok only when every source is in the archive whole.
   --  @param Before A tar this unit reads whose entries the new archive begins
   --    with, each as it is stored there; "" for none.
   procedure Write
     (Format      : Tar_Format;
      Input_Paths : Files.Types.String_Vectors.Vector;
      Entry_Names : Files.Types.String_Vectors.Vector;
      Output_Path : String;
      Status      : out Zlib.Status_Code;
      Before      : String := "");

   --  The archive's catalogue, read to its end, so that a damaged archive is
   --  known before a thing is extracted. A folder's name ends in '/', a
   --  leading "./" is dropped, and links are listed as the files they take
   --  the name of. Devices, pipes and sockets are not listed. The first
   --  entry's compressed size is the whole archive's.
   --
   --  @param Path The archive.
   --  @param Status Ok when it was read whole; Cancelled for a cancelled job,
   --    or when For_Time was up: what was found until then is returned.
   --  @param For_Time How long to read at most.
   --  @return Its entries in stored order, no further than one more than an
   --    extraction accepts.
   function List
     (Path     : String;
      Status   : out Zlib.Status_Code;
      For_Time : Duration := Duration'Last) return Zlib.Archive_Entry_Array;

   --  Extract Path below Directory, over nothing already there. The caller
   --  has checked its catalogue (List). A symbolic link is made last, so no
   --  entry is written through one, and only where it leads to a place below
   --  Directory; a hard link only to a file of the archive.
   --
   --  @param Path The archive.
   --  @param Directory An empty folder of the caller's own.
   --  @param Left_Out Set to how many links and special files were not made.
   --  @param Status Ok when all else was extracted; Cancelled for a
   --    cancelled job. What was written before a failure stays, for the
   --    caller to remove.
   --  @param Only The one file or folder to extract, as its path in the
   --    archive; "" for all.
   procedure Extract
     (Path      : String;
      Directory : String;
      Left_Out  : out Natural;
      Status    : out Zlib.Status_Code;
      Only      : String := "");

private

   --  Whether a symbolic link named Link_Name, saying Target, leads to a
   --  place below the folder both are extracted into, whatever the other
   --  links there are: Target is relative, climbs only at its start, and no
   --  further than Link_Name lies deep.
   --
   --  @param Link_Name The link's own path in the archive.
   --  @param Target What the link says.
   --  @return True when the link may be made.
   function Stays_Below (Link_Name, Target : String) return Boolean;

end Files.Operations.Archives.Tars;
