--  Writing over what files hold before they are removed, so that what was
--  deleted cannot be read back from where it lay.
package Files.File_System.Erasing is

   --  Write over the bytes of the file at Path, or of every file below it,
   --  and put that on the device. Nothing is removed. A link is left alone,
   --  as is a file that has another name (a hard link), which keeps it.
   --
   --  It reaches the place the file system says the file lies. One that
   --  writes changes elsewhere (copy-on-write), a snapshot, or an SSD that
   --  moves what it writes may keep the old bytes: no program can tell.
   --
   --  @param Path File or folder.
   --  @param Stop Asked between two writes whether to give up, or null.
   --  @return False when a file could not be written over, or it was given
   --    up: nothing may be removed then.
   function Overwrite
     (Path : String;
      Stop : access function return Boolean := null) return Boolean;

end Files.File_System.Erasing;
