with Zlib;

with Files.Types;

--  Archive writers that preserve selected directory entries as well as
--  files: one entry for every format, which checks the names once.
package Files.Operations.Archives.Writing is
   --  Whether an archive entry name can be stored: ZIP and 7z entry names use
   --  '/' as their only separator and readers treat '\' and ':' as path
   --  syntax, so names holding those (valid on POSIX) are refused.
   --
   --  @param Name Relative entry name, '/'-separated.
   --  @return True when no component holds a backslash, colon or NUL.
   function Portable_Entry_Name (Name : String) return Boolean is
     (for all C of Name => C not in ASCII.NUL | '\' | ':');

   --  Write Input_Paths as one archive of Format at Output_Path. Every entry
   --  name must be portable (Portable_Entry_Name), stay below the archive's
   --  root (Zlib.Safe_Entry_Path) and be distinct; a ZIP holds at most
   --  65_535 entries, each name shorter than that. A refused name, or a
   --  failed write, writes nothing the caller could publish.
   --
   --  @param Format The archive's format.
   --  @param Input_Paths Source files and directories, without following links.
   --  @param Entry_Names Relative names parallel to Input_Paths.
   --  @param Output_Path Staged output archive, published by the caller.
   --  @param Status Ok only when every source has been included.
   --  @param Password What a ZIP's files, or a 7z archive's files and names, are encrypted with; "" for none, as for
   --    every other format.
   procedure Write
     (Format      : Archive_Format;
      Input_Paths : Files.Types.String_Vectors.Vector;
      Entry_Names : Files.Types.String_Vectors.Vector;
      Output_Path : String;
      Status      : out Zlib.Status_Code;
      Password    : String := "");
end Files.Operations.Archives.Writing;
