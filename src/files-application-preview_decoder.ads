with Files.Images;

--  Quick Look's full-size preview, decoded off the UI thread. A camera
--  photo took 50 to 300 ms to read and decode, and moving through a folder
--  with Quick Look open paid that on every key. One worker task decodes
--  (Files.Application.Background_Slots): each requester (a window) has one slot, so a
--  newer request of its own replaces an older one not yet started, and one
--  window never cancels another's.
--
--  A request names the file's revision as well as its path (the stamp
--  Quick Look keeps, Files.Quick_Look.Source_Stamp_Of): a decode, or a
--  failure, read before the file was rewritten is never handed out for it
--  after, so a file previewed while still being written shows once done.
package Files.Application.Preview_Decoder is

   --  Ask for Path, at revision Stamp, decoded to fit within Size x Size for
   --  Owner. Replaces Owner's request if the worker has not started it;
   --  returns at once.
   --
   --  @param Owner The window asking.
   --  @param Path Image file.
   --  @param Stamp The file's revision as listed.
   --  @param Size Longest side of the decoded preview; Files.Images.Own_Size
   --    for the image unscaled.
   procedure Request (Owner : Window_Key; Path : String; Stamp : String; Size : Natural);

   --  Owner's decoded preview of Path at revision Stamp and size Size, once
   --  the worker has finished it. A decoded image is handed out once; a
   --  failure (Available False) is reported on every Take until Owner asks
   --  for another file or revision, so the caller never re-requests a file
   --  that cannot be decoded, and asks again once it changes.
   --
   --  @param Owner The window asking.
   --  @param Path The file it previews.
   --  @param Stamp The file's revision as listed now.
   --  @param Size As the request was made with.
   --  @param Image The decoded preview when Ready (Available False when the
   --    file could not be decoded).
   --  @param Ready True when a result for Path at Stamp was waiting.
   --  @param Asked True when Path at Stamp is asked for, decoding or ready
   --    for Owner; False when the caller must Request it (another file, or
   --    this one since changed).
   procedure Take
     (Owner : Window_Key;
      Path  : String;
      Stamp : String;
      Size  : Natural;
      Image : out Files.Images.Decoded_Image;
      Ready : out Boolean;
      Asked : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Preview_Decoder;
