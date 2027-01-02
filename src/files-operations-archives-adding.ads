with Zlib;

with Files.Types;

--  Adding files and folders to an archive that is there: what it holds is
--  kept as it is stored, byte for byte in a ZIP and entry for entry in a tar,
--  and the whole is written as a new archive for the caller to put in its
--  place. A 7z holds one list of everything at its end that no writer adds
--  to, so it is extracted and written anew.
package Files.Operations.Archives.Adding is

   --  The names at the archive's top: of its files, and of the folders
   --  everything else lies in.
   --
   --  @param Archive The archive.
   --  @param Format What it is.
   --  @param Status Ok when its catalogue was read whole.
   --  @return Each once, as the archive spells it.
   function Top_Names
     (Archive : String;
      Format  : Archive_Format;
      Status  : out Zlib.Status_Code) return Files.Types.String_Sets.Set;

   --  Write a new archive that holds what Archive does and Input_Paths after
   --  it. What a failure leaves at Output_Path the caller removes.
   --
   --  @param Archive The archive.
   --  @param Format What it is.
   --  @param Input_Paths Source files and directories, without following links.
   --  @param Entry_Names Relative names parallel to Input_Paths, none of them
   --    in Archive.
   --  @param Output_Path The new archive; nothing may be there.
   --  @param Scratch A folder of the caller's own, which the work may fill.
   --  @param Status Ok only when all of both is in the new archive;
   --    Password_Required for a protected 7z, Unsupported_Method for an archive
   --    that is, or would become, too large for its plain format, or that
   --    holds what could not be kept.
   procedure Write
     (Archive     : String;
      Format      : Archive_Format;
      Input_Paths : Files.Types.String_Vectors.Vector;
      Entry_Names : Files.Types.String_Vectors.Vector;
      Output_Path : String;
      Scratch     : String;
      Status      : out Zlib.Status_Code);

end Files.Operations.Archives.Adding;
