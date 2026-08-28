*&---------------------------------------------------------------------*
*& Kütüphane Odata Projesi - Kitap RFC Fonksiyon Modülleri
*& Fonksiyon Grubu: ZKC_FG_BOOK
*& Tablo: ZKC_T_BOOK
*&---------------------------------------------------------------------*

*&---------------------------------------------------------------------*
*& Function ZKC_RFC_BOOK_GET_LIST
*&---------------------------------------------------------------------*
*& IMPORTING
*&   VALUE(IV_STATUS) TYPE CHAR1 OPTIONAL
*& EXPORTING
*&   VALUE(ET_BOOK) TYPE ZKC_TT_BOOK
*& RAISING
*&   ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_BOOK_GET_LIST.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_STATUS) TYPE CHAR1 OPTIONAL
*"  EXPORTING
*"     VALUE(ET_BOOK) TYPE ZKC_TT_BOOK
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  " Eğer statü verilmişse statüye göre, verilmemişse tüm kitapları getir
  IF iv_status IS NOT INITIAL.
    SELECT * FROM zkc_t_book INTO TABLE et_book
      WHERE status = iv_status.
  ELSE.
    SELECT * FROM zkc_t_book INTO TABLE et_book.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_BOOK_GET
*&---------------------------------------------------------------------*
*& IMPORTING
*&   VALUE(IV_BOOK_ID) TYPE ZKC_DE_BOOK_ID
*& EXPORTING
*&   VALUE(ES_BOOK) TYPE ZKC_S_BOOK
*& RAISING
*&   ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_BOOK_GET.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_BOOK_ID) TYPE ZKC_DE_BOOK_ID
*"  EXPORTING
*"     VALUE(ES_BOOK) TYPE ZKC_S_BOOK
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  " İlgili ID'ye sahip kitabı getir
  SELECT SINGLE * FROM zkc_t_book INTO es_book
    WHERE book_id = iv_book_id.

  IF sy-subrc <> 0.
    " Kitap bulunamadı hatası fırlat
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = 'Kitap bulunamadı.'.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_BOOK_CREATE
*&---------------------------------------------------------------------*
*& IMPORTING
*&   VALUE(IS_BOOK) TYPE ZKC_S_BOOK
*& EXPORTING
*&   VALUE(ES_BOOK) TYPE ZKC_S_BOOK
*& RAISING
*&   ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_BOOK_CREATE.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IS_BOOK) TYPE ZKC_S_BOOK
*"  EXPORTING
*"     VALUE(ES_BOOK) TYPE ZKC_S_BOOK
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: lv_max_id TYPE zkc_de_book_id,
        ls_new_book TYPE zkc_t_book.

  " Gerekli alanların kontrolü
  IF is_book-title IS INITIAL.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Kitap başlığı boş olamaz.'.
  ENDIF.
  IF is_book-author IS INITIAL.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Yazar boş olamaz.'.
  ENDIF.
  IF is_book-isbn IS INITIAL.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'ISBN boş olamaz.'.
  ENDIF.

  " Yeni ID oluşturma (Maksimum ID + 1)
  SELECT MAX( book_id ) FROM zkc_t_book INTO lv_max_id.
  lv_max_id = lv_max_id + 1.

  " Yeni kayıt değerlerini atama
  ls_new_book-book_id = lv_max_id.
  ls_new_book-isbn = is_book-isbn.
  ls_new_book-title = is_book-title.
  ls_new_book-author = is_book-author.
  
  " Statü boş veya farklıysa 'A' (Müsait) varsayılan olarak ayarla
  IF is_book-status IS INITIAL OR ( is_book-status <> 'A' AND is_book-status <> 'L' ).
    ls_new_book-status = 'A'.
  ELSE.
    ls_new_book-status = is_book-status.
  ENDIF.

  " Veritabanına ekle
  INSERT zkc_t_book FROM ls_new_book.

  IF sy-subrc = 0.
    COMMIT WORK AND WAIT.
    es_book = ls_new_book.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Kitap oluşturulurken hata oluştu.'.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_BOOK_UPDATE
*&---------------------------------------------------------------------*
*& IMPORTING
*&   VALUE(IS_BOOK) TYPE ZKC_S_BOOK
*& EXPORTING
*&   VALUE(ES_BOOK) TYPE ZKC_S_BOOK
*& RAISING
*&   ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_BOOK_UPDATE.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IS_BOOK) TYPE ZKC_S_BOOK
*"  EXPORTING
*"     VALUE(ES_BOOK) TYPE ZKC_S_BOOK
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: ls_db_book TYPE zkc_t_book.

  " Kitabın var olup olmadığını kontrol et
  SELECT SINGLE * FROM zkc_t_book INTO ls_db_book
    WHERE book_id = is_book-book_id.

  IF sy-subrc <> 0.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Güncellenecek kitap bulunamadı.'.
  ENDIF.

  " Değerleri güncelle
  ls_db_book-isbn = is_book-isbn.
  ls_db_book-title = is_book-title.
  ls_db_book-author = is_book-author.
  
  IF is_book-status = 'A' OR is_book-status = 'L'.
    ls_db_book-status = is_book-status.
  ENDIF.

  " Veritabanını güncelle
  UPDATE zkc_t_book FROM ls_db_book.

  IF sy-subrc = 0.
    COMMIT WORK AND WAIT.
    es_book = ls_db_book.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Kitap güncellenirken hata oluştu.'.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_BOOK_DELETE
*&---------------------------------------------------------------------*
*& IMPORTING
*&   VALUE(IV_BOOK_ID) TYPE ZKC_DE_BOOK_ID
*& EXPORTING
*&   VALUE(ET_RETURN) TYPE BAPIRET2_T
*& RAISING
*&   ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_BOOK_DELETE.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_BOOK_ID) TYPE ZKC_DE_BOOK_ID
*"  EXPORTING
*"     VALUE(ET_RETURN) TYPE BAPIRET2_T
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: ls_db_book TYPE zkc_t_book,
        ls_return  TYPE bapiret2.

  " Kitabın var olup olmadığını kontrol et
  SELECT SINGLE * FROM zkc_t_book INTO ls_db_book
    WHERE book_id = iv_book_id.

  IF sy-subrc <> 0.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Silinecek kitap bulunamadı.'.
  ENDIF.

  " Ödünçte olan bir kitap silinemez
  IF ls_db_book-status = 'L'.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Ödünç verilmiş bir kitap silinemez.'.
  ENDIF.

  " Veritabanından sil
  DELETE FROM zkc_t_book WHERE book_id = iv_book_id.

  IF sy-subrc = 0.
    COMMIT WORK AND WAIT.
    " Başarılı mesajı ekle
    CLEAR ls_return.
    ls_return-type = 'S'.
    ls_return-id = 'ZKC_MSG'. " Varsayılan mesaj sınıfı örneği
    ls_return-number = '000'.
    ls_return-message = 'Kitap başarıyla silindi.'.
    APPEND ls_return TO et_return.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception EXPORTING text = 'Kitap silinirken hata oluştu.'.
  ENDIF.

ENDFUNCTION.
