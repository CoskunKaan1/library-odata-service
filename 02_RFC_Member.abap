*&---------------------------------------------------------------------*
*& Function Group: ZKC_FG_MEMBER
*& Description: Kütüphane Üye Yönetimi RFC Fonksiyonları
*&---------------------------------------------------------------------*

*&---------------------------------------------------------------------*
*& 1. ZKC_RFC_MEMBER_GET_LIST
*&---------------------------------------------------------------------*
* SE37 Arayüz Tanımı:
* IMPORTING
*   IV_STATUS TYPE CHAR1 OPTIONAL
* EXPORTING
*   ET_MEMBER TYPE ZKC_TT_MEMBER
* RAISING
*   ZCX_KC_EXCEPTION
*
* Test Senaryosu:
* IV_STATUS = 'A' girilerek sadece aktif üyelerin listelendiği test edilir.
* IV_STATUS boş bırakılarak tüm üyelerin listelendiği test edilir.
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_MEMBER_GET_LIST.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_STATUS) TYPE  CHAR1 OPTIONAL
*"  EXPORTING
*"     VALUE(ET_MEMBER) TYPE  ZKC_TT_MEMBER
*"  RAISING
*"      ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------
  
  IF iv_status IS NOT INITIAL.
    SELECT * FROM zkc_t_member INTO TABLE @et_member WHERE status = @iv_status.
  ELSE.
    SELECT * FROM zkc_t_member INTO TABLE @et_member.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& 2. ZKC_RFC_MEMBER_GET
*&---------------------------------------------------------------------*
* SE37 Arayüz Tanımı:
* IMPORTING
*   IV_MEMBER_ID TYPE ZKC_DE_MEMBER_ID
* EXPORTING
*   ES_MEMBER TYPE ZKC_S_MEMBER
* RAISING
*   ZCX_KC_EXCEPTION
*
* Test Senaryosu:
* Sistemde var olan bir üye numarası girilerek bilgilerin doğru döndüğü doğrulanır.
* Sistemde olmayan bir numara (örn: 9999999999) girilerek 'Üye bulunamadı' 
* hatasının fırlatıldığı test edilir.
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_MEMBER_GET.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_MEMBER_ID) TYPE  ZKC_DE_MEMBER_ID
*"  EXPORTING
*"     VALUE(ES_MEMBER) TYPE  ZKC_S_MEMBER
*"  RAISING
*"      ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------
  
  DATA: lv_msg TYPE string.

  SELECT SINGLE * FROM zkc_t_member INTO @es_member
    WHERE member_id = @iv_member_id.

  IF sy-subrc <> 0.
    lv_msg = |Üye bulunamadı: { iv_member_id }|.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = lv_msg.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& 3. ZKC_RFC_MEMBER_CREATE
*&---------------------------------------------------------------------*
* SE37 Arayüz Tanımı:
* IMPORTING
*   IS_MEMBER TYPE ZKC_S_MEMBER
* EXPORTING
*   ES_MEMBER TYPE ZKC_S_MEMBER
* RAISING
*   ZCX_KC_EXCEPTION
*
* Test Senaryosu:
* FIRST_NAME ve LAST_NAME dolu olarak IS_MEMBER gönderilir.
* Başarılı kayıttan sonra ES_MEMBER içinde yeni atanan MEMBER_ID 
* ve 'A' (Aktif) statüsünün döndüğü doğrulanır.
* İsim veya soyisim boş gönderilerek hata fırlatıldığı test edilir.
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_MEMBER_CREATE.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IS_MEMBER) TYPE  ZKC_S_MEMBER
*"  EXPORTING
*"     VALUE(ES_MEMBER) TYPE  ZKC_S_MEMBER
*"  RAISING
*"      ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: lv_max_id TYPE zkc_t_member-member_id.

  " Validasyonlar
  IF is_member-first_name IS INITIAL OR is_member-last_name IS INITIAL.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = 'Üye adı ve soyadı boş olamaz.'.
  ENDIF.

  " Yeni ID oluşturma
  SELECT MAX( member_id ) FROM zkc_t_member INTO @lv_max_id.
  
  es_member = is_member.
  es_member-member_id = lv_max_id + 1.
  
  " Varsayılan statü
  IF es_member-status IS INITIAL.
    es_member-status = 'A'.
  ENDIF.

  " Veritabanı kaydı
  INSERT zkc_t_member FROM @es_member.
  IF sy-subrc = 0.
    COMMIT WORK AND WAIT.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = 'Üye kaydedilirken bir hata oluştu.'.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& 4. ZKC_RFC_MEMBER_UPDATE
*&---------------------------------------------------------------------*
* SE37 Arayüz Tanımı:
* IMPORTING
*   IS_MEMBER TYPE ZKC_S_MEMBER
* EXPORTING
*   ES_MEMBER TYPE ZKC_S_MEMBER
* RAISING
*   ZCX_KC_EXCEPTION
*
* Test Senaryosu:
* Var olan bir üyenin bilgileri değiştirilerek gönderilir. 
* Güncelleme sonrasında ES_MEMBER ile güncel verilerin döndüğü test edilir.
* Olmayan bir ID veya boş isim bilgisi ile hata fırlatıldığı kontrol edilir.
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_MEMBER_UPDATE.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IS_MEMBER) TYPE  ZKC_S_MEMBER
*"  EXPORTING
*"     VALUE(ES_MEMBER) TYPE  ZKC_S_MEMBER
*"  RAISING
*"      ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: ls_existing TYPE zkc_t_member,
        lv_msg      TYPE string.

  " Üyenin varlık kontrolü
  SELECT SINGLE * FROM zkc_t_member INTO @ls_existing
    WHERE member_id = @is_member-member_id.

  IF sy-subrc <> 0.
    lv_msg = |Güncellenecek üye bulunamadı: { is_member-member_id }|.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = lv_msg.
  ENDIF.

  " Validasyonlar
  IF is_member-first_name IS INITIAL OR is_member-last_name IS INITIAL.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = 'Üye adı ve soyadı boş olamaz.'.
  ENDIF.

  " Güncelleme işlemi
  UPDATE zkc_t_member FROM @is_member.
  IF sy-subrc = 0.
    COMMIT WORK AND WAIT.
    es_member = is_member.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = 'Üye güncellenirken bir hata oluştu.'.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& 5. ZKC_RFC_MEMBER_DELETE
*&---------------------------------------------------------------------*
* SE37 Arayüz Tanımı:
* IMPORTING
*   IV_MEMBER_ID TYPE ZKC_DE_MEMBER_ID
* EXPORTING
*   ET_RETURN TYPE BAPIRET2_T
* RAISING
*   ZCX_KC_EXCEPTION
*
* Test Senaryosu:
* Üzerinde aktif ödünç kitap (ZKC_T_LOAN tablosunda RETURN_DATE boş) 
* bulunan bir üye silinmek istendiğinde hata fırlatıldığı test edilir.
* Üzerinde işlem olmayan bir üyenin başarıyla silindiği, ET_RETURN 
* ile 'S' tipi başarılı mesajının döndüğü test edilir.
*&---------------------------------------------------------------------*
FUNCTION ZKC_RFC_MEMBER_DELETE.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_MEMBER_ID) TYPE  ZKC_DE_MEMBER_ID
*"  EXPORTING
*"     VALUE(ET_RETURN) TYPE  BAPIRET2_T
*"  RAISING
*"      ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: ls_existing TYPE zkc_t_member,
        lv_count    TYPE i,
        lv_msg      TYPE string,
        ls_return   TYPE bapiret2.

  " Üye var mı kontrolü
  SELECT SINGLE * FROM zkc_t_member INTO @ls_existing
    WHERE member_id = @iv_member_id.

  IF sy-subrc <> 0.
    lv_msg = |Silinecek üye bulunamadı: { iv_member_id }|.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = lv_msg.
  ENDIF.

  " Aktif ödünç alınan kitap kontrolü
  SELECT COUNT( * ) FROM zkc_t_loan INTO @lv_count
    WHERE member_id = @iv_member_id
      AND return_date IS INITIAL.

  IF lv_count > 0.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = 'Üyenin üzerinde aktif olarak ödünç alınmış kitap bulunmaktadır. Silinemez.'.
  ENDIF.

  " Silme işlemi
  DELETE FROM zkc_t_member WHERE member_id = @iv_member_id.
  IF sy-subrc = 0.
    COMMIT WORK AND WAIT.
    
    ls_return-type    = 'S'.
    ls_return-id      = 'ZLIB'.
    ls_return-number  = '000'.
    ls_return-message = 'Üye başarıyla silindi.'.
    APPEND ls_return TO et_return.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        text = 'Üye silinirken bir hata oluştu.'.
  ENDIF.

ENDFUNCTION.
